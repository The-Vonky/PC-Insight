namespace PCInsight.Core;

public enum AbortReason { None, UserCancel, Deadline, OverTemperature, SensorLost, LowMemory, EngineError }

public interface ITemperatureSource
{
    /// <summary>Hottest verified temperature in Celsius, or null if unavailable right now.</summary>
    double? ReadMaxTemperatureC();
}

public sealed record TelemetrySample(double? TempC, double? ClockMHz, double? PowerW);

/// <summary>Optional richer source: one read gives temperature plus CPU clock and package power.</summary>
public interface ITelemetrySource : ITemperatureSource
{
    TelemetrySample ReadSample();
}

public static class ThrottleAnalysis
{
    /// <summary>
    /// Drop of the median clock in the last 20% of samples versus the first 20%, in percent (negative = clock rose).
    /// This is an observation, not proof of throttling. Null if there are fewer than 10 valid samples.
    /// </summary>
    public static double? ClockDropPercent(IReadOnlyList<double> clocks)
    {
        var v = clocks.Where(c => double.IsFinite(c) && c > 0).ToList();
        if (v.Count < 10) return null;
        int n = Math.Max(2, v.Count / 5);
        static double Median(List<double> l) { l.Sort(); return l.Count % 2 == 1 ? l[l.Count / 2] : (l[l.Count / 2 - 1] + l[l.Count / 2]) / 2; }
        double first = Median(v.Take(n).ToList()), last = Median(v.Skip(v.Count - n).ToList());
        return (first - last) / first * 100;
    }
}

public static class TemperatureAggregator
{
    /// <summary>
    /// The watchdog may only trust a reading when the CPU temperature is known: a GPU (or disk) reading alone must
    /// never count as "sensor available" for a CPU load. When the CPU is known, the hotter of CPU/GPU is used.
    /// </summary>
    public static double? Combine(double? cpuC, double? gpuC)
    {
        static bool Ok(double? v) => v is double d && double.IsFinite(d) && d > 0 && d < 150;
        if (!Ok(cpuC)) return null;
        return Ok(gpuC) ? Math.Max(cpuC!.Value, gpuC!.Value) : cpuC;
    }
}

public sealed record SafetyPolicy
{
    public double MaxTemperatureC { get; init; } = 90;
    public TimeSpan MaxDuration { get; init; } = TimeSpan.FromMinutes(30);
    public TimeSpan SensorStaleAfter { get; init; } = TimeSpan.FromSeconds(3);
    public TimeSpan PollInterval { get; init; } = TimeSpan.FromMilliseconds(250);
    /// <summary>Without a working temperature sensor load is capped to this duration and needs explicit opt-in.</summary>
    public TimeSpan UnsensoredMaxDuration { get; init; } = TimeSpan.FromSeconds(60);
    public bool AllowWithoutSensor { get; init; }
    /// <summary>Never use more than this fraction of currently available memory for RAM tests.</summary>
    public double MaxMemoryFraction { get; init; } = 0.5;
    /// <summary>Minimum free fraction kept on a volume during disk tests.</summary>
    public double MinFreeDiskFractionAfter { get; init; } = 0.10;
}

public sealed record StressConsent(bool Accepted, bool IsAuthorizedMachine, string Acknowledgement)
{
    public const string RequiredAcknowledgement = "ENTENDO";
    public bool IsValid => Accepted && IsAuthorizedMachine &&
        string.Equals(Acknowledgement?.Trim(), RequiredAcknowledgement, StringComparison.OrdinalIgnoreCase);
}

public sealed record GateDecision(bool Allowed, IReadOnlyList<string> Reasons, TimeSpan EffectiveDuration);

/// <summary>Pure preflight for any load run (benchmark or stress). Fails closed.</summary>
public static class StressGate
{
    public static GateDecision Evaluate(SafetyPolicy policy, StressConsent? consent, bool sensorAvailable,
        TimeSpan requestedDuration, bool onBatteryUnplugged = false)
    {
        var reasons = new List<string>();
        if (consent is null || !consent.IsValid) reasons.Add("ConsentMissingOrInvalid");
        if (!double.IsFinite(policy.MaxTemperatureC) || policy.MaxTemperatureC <= 0 || policy.MaxTemperatureC > 100)
            reasons.Add("InvalidTemperatureLimit");
        if (requestedDuration <= TimeSpan.Zero) reasons.Add("InvalidDuration");
        if (policy.MaxDuration <= TimeSpan.Zero) reasons.Add("InvalidMaxDuration");
        if (policy.MaxMemoryFraction is <= 0 or > 0.8) reasons.Add("InvalidMemoryFraction");
        if (onBatteryUnplugged) reasons.Add("OnBatteryPower");

        var effective = requestedDuration < policy.MaxDuration ? requestedDuration : policy.MaxDuration;
        if (!sensorAvailable)
        {
            if (!policy.AllowWithoutSensor) reasons.Add("NoTemperatureSensor");
            else if (effective > policy.UnsensoredMaxDuration) effective = policy.UnsensoredMaxDuration;
        }
        return new(reasons.Count == 0, reasons, effective);
    }
}

/// <summary>
/// Independent watchdog on a dedicated OS thread (not the thread pool, not the UI): cancels the run when
/// the deadline passes, the temperature limit is reached, or the sensor goes stale. Workers only observe Token.
/// </summary>
public sealed class SafetyGuard : IDisposable
{
    private readonly CancellationTokenSource _cts = new();
    private readonly Thread _thread;
    private readonly SafetyPolicy _policy;
    private readonly ITemperatureSource? _sensor;
    private readonly TimeSpan _deadline;
    private readonly Func<DateTime> _clock;
    private int _reason;

    public CancellationToken Token => _cts.Token;
    public AbortReason Reason => (AbortReason)Volatile.Read(ref _reason);
    public double? PeakTemperatureC { get; private set; }
    private readonly List<TelemetrySample> _samples = new();
    private readonly object _samplesLock = new();
    public IReadOnlyList<TelemetrySample> Samples { get { lock (_samplesLock) return _samples.ToList(); } }

    public SafetyGuard(SafetyPolicy policy, ITemperatureSource? sensor, TimeSpan deadline,
        CancellationToken userCancel = default, Func<DateTime>? clock = null)
    {
        _policy = policy; _sensor = sensor; _deadline = deadline; _clock = clock ?? (() => DateTime.UtcNow);
        userCancel.Register(() => Trip(AbortReason.UserCancel));
        _thread = new Thread(Loop) { IsBackground = true, Name = "PCInsight.SafetyGuard", Priority = ThreadPriority.AboveNormal };
    }

    public void Start() => _thread.Start();

    public void Trip(AbortReason reason)
    {
        Interlocked.CompareExchange(ref _reason, (int)reason, (int)AbortReason.None);
        try { _cts.Cancel(); } catch (ObjectDisposedException) { }
    }

    private void Loop()
    {
        var start = _clock();
        var lastGood = start;
        while (!_cts.IsCancellationRequested)
        {
            var now = _clock();
            if (now - start >= _deadline) { Trip(AbortReason.Deadline); return; }
            if (_sensor is not null)
            {
                double? t = null;
                try
                {
                    if (_sensor is ITelemetrySource ts)
                    {
                        var smp = ts.ReadSample();
                        t = smp.TempC;
                        lock (_samplesLock) if (_samples.Count < 20000) _samples.Add(smp);
                    }
                    else t = _sensor.ReadMaxTemperatureC();
                }
                catch { }
                if (t is double v && double.IsFinite(v) && v > -40 && v < 150)
                {
                    lastGood = now;
                    PeakTemperatureC = PeakTemperatureC is double p && p > v ? p : v;
                    if (v >= _policy.MaxTemperatureC) { Trip(AbortReason.OverTemperature); return; }
                }
                else if (now - lastGood > _policy.SensorStaleAfter) { Trip(AbortReason.SensorLost); return; }
            }
            _cts.Token.WaitHandle.WaitOne(_policy.PollInterval);
        }
    }

    public void Dispose()
    {
        try { _cts.Cancel(); } catch (ObjectDisposedException) { }
        _thread.Join(TimeSpan.FromSeconds(2));
        _cts.Dispose();
    }
}
