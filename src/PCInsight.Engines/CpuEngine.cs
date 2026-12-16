using System.Diagnostics;
using PCInsight.Core;

namespace PCInsight.Engines;

/// <summary>
/// CPU load + compute verification. Each worker repeatedly runs a deterministic integer/float kernel and
/// compares its result with a reference computed once; any mismatch is a verified computation error.
/// </summary>
public static class CpuEngine
{
    // Deterministic kernel: integer mixing (xorshift/multiply) + double FMA chain. Pure function of the seed.
    public static (ulong Int, double Flt) Kernel(ulong seed, int rounds)
    {
        ulong x = seed | 1;
        double a = 1.0000001, b = 0.9999999, acc = 0.5;
        for (int i = 0; i < rounds; i++)
        {
            x ^= x << 13; x ^= x >> 7; x ^= x << 17;
            x *= 0x9E3779B97F4A7C15UL;
            acc = Math.FusedMultiplyAdd(acc, a, b * (x & 0xFFFF) * 1e-9);
            if (acc > 1e6) acc *= 1e-6;
        }
        return (x, acc);
    }

    public static EngineResult Run(int threads, SafetyGuard guard, TimeSpan duration, int rounds = 200_000)
    {
        if (threads < 1 || threads > 1024) return Refused("InvalidThreadCount");
        var reference = Kernel(0xC0FFEE, rounds);
        long errors = 0, blocks = 0;
        var sw = Stopwatch.StartNew();
        using var local = CancellationTokenSource.CreateLinkedTokenSource(guard.Token);
        local.CancelAfter(duration);
        var workers = new Thread[threads];
        for (int t = 0; t < threads; t++)
        {
            workers[t] = new Thread(() =>
            {
                while (!local.IsCancellationRequested)
                {
                    var r = Kernel(0xC0FFEE, rounds);
                    if (r.Int != reference.Int || BitConverter.DoubleToInt64Bits(r.Flt) != BitConverter.DoubleToInt64Bits(reference.Flt))
                        Interlocked.Increment(ref errors);
                    Interlocked.Increment(ref blocks);
                }
            }) { IsBackground = true, Name = $"PCInsight.Cpu{t}" };
            workers[t].Start();
        }
        foreach (var w in workers) w.Join();
        sw.Stop();
        var reason = guard.Reason;
        var outcome = reason switch
        {
            AbortReason.None or AbortReason.Deadline => RunOutcome.Completed,
            AbortReason.UserCancel => RunOutcome.Cancelled,
            _ => RunOutcome.AbortedBySafety
        };
        var m = new List<Measurement>();
        string id = "cpu.kernel.blocks_per_s";
        if (outcome == RunOutcome.Completed && sw.Elapsed.TotalSeconds > 0)
            m.Add(Measurement.Ok(id, "blocks/s", blocks / sw.Elapsed.TotalSeconds));
        else
            m.Add(Measurement.Cancelled(id, "blocks/s", reason.ToString()));
        if (guard.PeakTemperatureC is double p) m.Add(Measurement.Ok("cpu.peak_temperature", "C", p));
        else m.Add(Measurement.Unavailable("cpu.peak_temperature", "C", "NoSensor"));
        var samples = guard.Samples;
        var clocks = samples.Where(x => x.ClockMHz is > 0).Select(x => x.ClockMHz!.Value).ToList();
        var watts = samples.Where(x => x.PowerW is > 0).Select(x => x.PowerW!.Value).ToList();
        if (clocks.Count >= 10)
        {
            m.Add(Measurement.Ok("cpu.clock_avg", "MHz", clocks.Average()));
            m.Add(Measurement.Ok("cpu.clock_min", "MHz", clocks.Min()));
            if (ThrottleAnalysis.ClockDropPercent(clocks) is double drop)
                m.Add(new Measurement("cpu.clock_drop_first_vs_last_20pct", "percent", drop, MeasurementState.Measured,
                    "Observacao: queda sustentada do clock sugere limite termico ou de potencia; nao e prova."));
        }
        else m.Add(Measurement.Unavailable("cpu.clock_avg", "MHz", "NoClockTelemetry"));
        if (watts.Count >= 10) { m.Add(Measurement.Ok("cpu.power_avg", "W", watts.Average())); m.Add(Measurement.Ok("cpu.power_max", "W", watts.Max())); }
        else m.Add(Measurement.Unavailable("cpu.power_avg", "W", "NoPowerTelemetry"));
        return new("cpu", outcome, outcome == RunOutcome.Completed ? AbortReason.None : reason, sw.Elapsed, errors, m, $"threads={threads}; rounds={rounds}; blocks={blocks}");
    }

    private static EngineResult Refused(string why) =>
        new("cpu", RunOutcome.Refused, AbortReason.None, TimeSpan.Zero, 0, [], why);
}
