using PCInsight.Core;
using PCInsight.Engines;

int checks = 0;
void Check<T>(string name, T actual, T expected)
{
    if (!EqualityComparer<T>.Default.Equals(actual, expected))
        throw new InvalidOperationException($"{name}: expected {expected}; actual {actual}");
    checks++;
}
void True(string name, bool v) => Check(name, v, true);

var good = new StressConsent(true, true, "entendo");
var pol = new SafetyPolicy();
var oneMin = TimeSpan.FromMinutes(1);

// --- Gate (fail closed) ---
True("gate ok", StressGate.Evaluate(pol, good, true, oneMin).Allowed);
Check("no consent", StressGate.Evaluate(pol, null, true, oneMin).Reasons.Contains("ConsentMissingOrInvalid"), true);
Check("bad ack", StressGate.Evaluate(pol, good with { Acknowledgement = "sim" }, true, oneMin).Allowed, false);
Check("not authorized", StressGate.Evaluate(pol, good with { IsAuthorizedMachine = false }, true, oneMin).Allowed, false);
Check("no sensor refused", StressGate.Evaluate(pol, good, false, oneMin).Reasons.Contains("NoTemperatureSensor"), true);
var un = StressGate.Evaluate(pol with { AllowWithoutSensor = true }, good, false, TimeSpan.FromMinutes(20));
True("no sensor optin allowed", un.Allowed);
Check("no sensor capped", un.EffectiveDuration, TimeSpan.FromSeconds(60));
Check("duration capped by policy", StressGate.Evaluate(pol, good, true, TimeSpan.FromHours(5)).EffectiveDuration, pol.MaxDuration);
Check("battery blocked", StressGate.Evaluate(pol, good, true, oneMin, onBatteryUnplugged: true).Allowed, false);
Check("bad temp limit", StressGate.Evaluate(pol with { MaxTemperatureC = 130 }, good, true, oneMin).Allowed, false);
Check("zero duration", StressGate.Evaluate(pol, good, true, TimeSpan.Zero).Allowed, false);

// --- Temperature aggregation: GPU alone must never satisfy a CPU watchdog ---
Check("agg gpu only -> null", TemperatureAggregator.Combine(null, 50.5), (double?)null);
Check("agg cpu only", TemperatureAggregator.Combine(60, null), (double?)60);
Check("agg max of both", TemperatureAggregator.Combine(60, 75), (double?)75);
Check("agg cpu hotter", TemperatureAggregator.Combine(80, 50), (double?)80);
Check("agg cpu nan", TemperatureAggregator.Combine(double.NaN, 50), (double?)null);
Check("agg cpu zero", TemperatureAggregator.Combine(0, 50), (double?)null);

// --- Throttle analysis + telemetry ---
Check("drop none (few samples)", ThrottleAnalysis.ClockDropPercent([4000, 4000, 4000]), (double?)null);
Check("drop flat", ThrottleAnalysis.ClockDropPercent(Enumerable.Repeat(4000.0, 20).ToList()), (double?)0);
var falling = Enumerable.Range(0, 20).Select(i => i < 10 ? 4000.0 : 3000.0).ToList();
Check("drop 25pct", ThrottleAnalysis.ClockDropPercent(falling), (double?)25);
True("drop negative when rising", ThrottleAnalysis.ClockDropPercent(Enumerable.Range(0, 20).Select(i => 3000.0 + i * 50).ToList()) < 0);
Check("drop ignores zeros/nan", ThrottleAnalysis.ClockDropPercent(Enumerable.Repeat(double.NaN, 30).ToList()), (double?)null);
using (var g = new SafetyGuard(pol, new FakeTelemetry(), TimeSpan.FromSeconds(30)))
{
    g.Start();
    var r = CpuEngine.Run(2, g, TimeSpan.FromSeconds(6));
    True("telemetry samples collected", g.Samples.Count >= 10);
    True("clock_avg reported", r.Measurements.Any(x => x.Id == "cpu.clock_avg" && x.State == MeasurementState.Measured && x.Value == 4000));
    True("power reported", r.Measurements.Any(x => x.Id == "cpu.power_max" && x.Value == 65));
    True("drop reported", r.Measurements.Any(x => x.Id == "cpu.clock_drop_first_vs_last_20pct"));
    Check("peak temp from telemetry", g.PeakTemperatureC, (double?)70);
}

// --- Health rules ---
Check("temp null unknown", ThermalRules.ClassifyCpuGpu(null), HealthLevel.Unknown);
Check("temp nan unknown", ThermalRules.ClassifyCpuGpu(double.NaN), HealthLevel.Unknown);
Check("temp 70", ThermalRules.ClassifyCpuGpu(70), HealthLevel.Good);
Check("temp 85", ThermalRules.ClassifyCpuGpu(85), HealthLevel.Watch);
Check("temp 97", ThermalRules.ClassifyCpuGpu(97), HealthLevel.Critical);
var none = new StorageHealthInput(null, null, null, null, null, null, null, null, null, null, null);
Check("smart nodata", StorageHealthRules.Assess("d", none)[0].Level, HealthLevel.Unknown);
Check("smart good", StorageHealthRules.Assess("d", none with { DevicePassed = true })[0].Level, HealthLevel.Good);
Check("smart failed", StorageHealthRules.Assess("d", none with { DevicePassed = false })[0].Level, HealthLevel.Critical);
True("pending critical", StorageHealthRules.Assess("d", none with { PendingSectors = 1 }).Any(f => f.Code == "PendingSectors" && f.Level == HealthLevel.Critical));
True("realloc watch", StorageHealthRules.Assess("d", none with { ReallocatedSectors = 2 }).Any(f => f.Level == HealthLevel.Watch));
True("nvme wear 85", StorageHealthRules.Assess("d", none with { NvmeWearPercent = 85 }).Any(f => f.Code == "WearHigh"));
True("latency spike watch", StorageHealthRules.Assess("d", none with { MaxLatencyMs = 3000 }).Any(f => f.Code == "LatencySpike" && f.Level == HealthLevel.Watch));
True("latency ok no finding", !StorageHealthRules.Assess("d", none with { MaxLatencyMs = 120 }).Any(f => f.Code == "LatencySpike"));
Check("battery good", BatteryRules.Assess(50000, 45000, 100).Level, HealthLevel.Good);
Check("battery worn", BatteryRules.Assess(50000, 15000, null).Level, HealthLevel.Critical);
Check("battery nodata", BatteryRules.Assess(null, 1, null).Level, HealthLevel.Unknown);
Check("measurement nan", Measurement.Ok("x", "u", double.NaN).State, MeasurementState.Failed);
Check("measurement unavailable null", Measurement.Unavailable("x", "u", "r").Value, (double?)null);

// --- Guard ---
using (var g = new SafetyGuard(pol, null, TimeSpan.FromMilliseconds(300))) { g.Start(); g.Token.WaitHandle.WaitOne(3000); Check("deadline", g.Reason, AbortReason.Deadline); }
using (var cts = new CancellationTokenSource())
using (var g = new SafetyGuard(pol, null, TimeSpan.FromSeconds(30), cts.Token)) { g.Start(); cts.Cancel(); g.Token.WaitHandle.WaitOne(3000); Check("user cancel", g.Reason, AbortReason.UserCancel); }
using (var g = new SafetyGuard(pol, new FakeSensor(() => 95), TimeSpan.FromSeconds(30))) { g.Start(); g.Token.WaitHandle.WaitOne(3000); Check("overtemp", g.Reason, AbortReason.OverTemperature); }
using (var g = new SafetyGuard(pol with { SensorStaleAfter = TimeSpan.FromMilliseconds(300) }, new FakeSensor(() => null), TimeSpan.FromSeconds(30))) { g.Start(); g.Token.WaitHandle.WaitOne(3000); Check("sensor lost", g.Reason, AbortReason.SensorLost); }
using (var g = new SafetyGuard(pol, new FakeSensor(() => throw new InvalidOperationException()), TimeSpan.FromSeconds(30)) ) { g.Start(); Thread.Sleep(100); True("throwing sensor not ok yet", g.Reason == AbortReason.None || g.Reason == AbortReason.SensorLost); }
// Hot-after-delay: tripping must abort a running CPU load quickly
int reads = 0;
using (var g = new SafetyGuard(pol, new FakeSensor(() => Interlocked.Increment(ref reads) > 4 ? 99 : 60), TimeSpan.FromSeconds(30)))
{
    g.Start();
    var r = CpuEngine.Run(Environment.ProcessorCount, g, TimeSpan.FromSeconds(20));
    Check("cpu abort outcome", r.Outcome, RunOutcome.AbortedBySafety);
    Check("cpu abort reason", r.AbortReason, AbortReason.OverTemperature);
    True("cpu aborted fast", r.Elapsed < TimeSpan.FromSeconds(5));
    Check("cpu no throughput when aborted", r.Measurements[0].State, MeasurementState.Cancelled);
    Check("cpu no errors", r.VerificationErrors, 0L);
}

// --- Engines ---
True("kernel deterministic", CpuEngine.Kernel(7, 1000) == CpuEngine.Kernel(7, 1000));
True("kernel seed-sensitive", CpuEngine.Kernel(7, 1000) != CpuEngine.Kernel(8, 1000));
using (var g = new SafetyGuard(pol, null, TimeSpan.FromSeconds(30))) { g.Start();
    var r = CpuEngine.Run(2, g, TimeSpan.FromMilliseconds(800));
    Check("cpu completes", r.Outcome, RunOutcome.Completed); True("cpu no errors", r.NoErrorObserved);
    Check("cpu throughput measured", r.Measurements[0].State, MeasurementState.Measured);
    Check("no sensor -> peak unavailable", r.Measurements[1].State, MeasurementState.Unavailable); }
Check("mem budget small", MemoryEngine.BudgetBytes(1030, pol), 0L);
Check("mem budget half", MemoryEngine.BudgetBytes(8192, pol), 4096L * 1024 * 1024);
Check("mem budget keeps 1GiB headroom", MemoryEngine.BudgetBytes(1500, pol), 476L * 1024 * 1024);
Check("mem budget nan", MemoryEngine.BudgetBytes(double.NaN, pol), 0L);
using (var g = new SafetyGuard(pol, null, TimeSpan.FromSeconds(60))) { g.Start();
    var r = MemoryEngine.Run(64L * 1024 * 1024, g);
    Check("mem completes", r.Outcome, RunOutcome.Completed); Check("mem errors", r.VerificationErrors, 0L);
    True("mem pattern throughput", r.Measurements.Any(x => x.Id == "memory.pattern_write_throughput" && x.Value > 0));
    True("mem no misleading 'write_bandwidth' id", !r.Measurements.Any(x => x.Id == "memory.write_bandwidth"));
    foreach (var id in new[] { "memory.bandwidth_write", "memory.bandwidth_read", "memory.bandwidth_copy" })
        True("mem " + id, r.Measurements.Any(x => x.Id == id && x.State == MeasurementState.Measured && x.Value > 1_000_000));
    Check("mem refuses tiny", MemoryEngine.Run(1024, g).Outcome, RunOutcome.Refused); }
// Disk: PCINSIGHT_TEST_DIR overrides the base folder (default: temp). A volume below the free-space floor
// legitimately refuses; that is reported as SKIPPED (with the reason), not as a failure.
var baseDir = Environment.GetEnvironmentVariable("PCINSIGHT_TEST_DIR");
var dir = (baseDir is { Length: > 0 } && Directory.Exists(baseDir)
    ? Directory.CreateDirectory(Path.Combine(baseDir, "pcinsight-" + Guid.NewGuid().ToString("N")))
    : Directory.CreateTempSubdirectory("pcinsight-")).FullName;
try
{
    using var g = new SafetyGuard(pol, null, TimeSpan.FromSeconds(60)); g.Start();
    var r = DiskEngine.Run(dir, 32L * 1024 * 1024, g, pol, 512);
    if (r.Outcome == RunOutcome.Refused)
    {
        var d = new DriveInfo(Path.GetPathRoot(dir)!);
        Console.WriteLine($"SKIPPED disk engine checks: refused ({r.Detail}) on {d.Name} free={d.AvailableFreeSpace / 1048576} MiB of {d.TotalSize / 1048576} MiB. Set PCINSIGHT_TEST_DIR to a folder on a volume with >10% free.");
    }
    else
    {
        Check("disk completes", r.Outcome, RunOutcome.Completed); Check("disk errors", r.VerificationErrors, 0L);
        True("disk metrics", r.Measurements.Count == 5 && r.Measurements.All(x => x.State == MeasurementState.Measured));
        Check("disk temp file removed", Directory.GetFileSystemEntries(dir).Length, 0);
    }
    Check("disk refuses tiny", DiskEngine.Run(dir, 1024, g, pol).Outcome, RunOutcome.Refused);
    Check("disk refuses huge", DiskEngine.Run(dir, long.MaxValue / 2, g, pol).Outcome, RunOutcome.Refused);
    Check("disk refuses missing dir", DiskEngine.Run(dir + "x", 32L * 1024 * 1024, g, pol).Outcome, RunOutcome.Refused);
}
finally { Directory.Delete(dir, true); }
Check("disk free floor", DiskEngine.MaxTestBytes(10_000_000_000, 100_000_000_000, pol), 0L);
Check("disk free ok", DiskEngine.MaxTestBytes(50_000_000_000, 100_000_000_000, pol), 40_000_000_000L);

Console.WriteLine($"PCInsight.Engines.Checks passed: {checks}");

sealed class FakeTelemetry : ITelemetrySource
{
    public double? ReadMaxTemperatureC() => 70;
    public TelemetrySample ReadSample() => new(70, 4000, 65);
}
sealed class FakeSensor(Func<double?> f) : ITemperatureSource { public double? ReadMaxTemperatureC() => f(); }
