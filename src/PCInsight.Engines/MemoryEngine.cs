using System.Diagnostics;
using System.Runtime.InteropServices;
using PCInsight.Core;

namespace PCInsight.Engines;

/// <summary>
/// RAM test over a bounded, explicitly sized native buffer: walking ones, address-in-address, inverted
/// address, and pseudo-random pattern passes, each verified. Tests only memory this process owns; it cannot
/// certify the whole physical RAM (use an offline tester for that).
/// </summary>
public static unsafe class MemoryEngine
{
    public static long BudgetBytes(double availableMiB, SafetyPolicy policy)
    {
        if (!double.IsFinite(availableMiB) || availableMiB <= 0) return 0;
        double mib = Math.Min(availableMiB * policy.MaxMemoryFraction, availableMiB - 1024);
        return mib < 16 ? 0 : (long)Math.Floor(mib) * 1024 * 1024;
    }

    public static EngineResult Run(long bytes, SafetyGuard guard, int passes = 1)
    {
        if (bytes < 16L * 1024 * 1024 || bytes > (long)int.MaxValue * 64)
            return new("memory", RunOutcome.Refused, AbortReason.None, TimeSpan.Zero, 0, [], "InvalidBudget");
        ulong words = (ulong)(bytes / 8);
        ulong* p = null;
        long errors = 0, touched = 0;
        var sw = Stopwatch.StartNew();
        try
        {
            p = (ulong*)NativeMemory.AlignedAlloc((nuint)(words * 8), 64);
            var ct = guard.Token;
            double writeSec = 0, readSec = 0;
            for (int pass = 0; pass < passes && !ct.IsCancellationRequested; pass++)
            {
                // Pattern generators: id -> value for word index i
                for (int pat = 0; pat < 4 && !ct.IsCancellationRequested; pat++)
                {
                    ulong Pattern(ulong i) => pat switch
                    {
                        0 => 1UL << (int)(i & 63),                         // walking ones
                        1 => i * 8,                                        // address-in-address
                        2 => ~(i * 8),                                     // inverted address
                        _ => Mix(i ^ (ulong)pass * 0x9E3779B97F4A7C15UL)   // pseudo-random
                    };
                    var t0 = sw.Elapsed.TotalSeconds;
                    for (ulong i = 0; i < words; i++)
                    {
                        p[i] = Pattern(i);
                        if ((i & 0xFFFFF) == 0 && ct.IsCancellationRequested) break;
                    }
                    writeSec += sw.Elapsed.TotalSeconds - t0;
                    if (ct.IsCancellationRequested) break;
                    Thread.MemoryBarrier();
                    t0 = sw.Elapsed.TotalSeconds;
                    for (ulong i = 0; i < words; i++)
                    {
                        if (p[i] != Pattern(i)) errors++;
                        if ((i & 0xFFFFF) == 0 && ct.IsCancellationRequested) break;
                    }
                    readSec += sw.Elapsed.TotalSeconds - t0;
                    touched += (long)words * 8;
                }
            }
            sw.Stop();
            var reason = guard.Reason;
            bool done = !ct.IsCancellationRequested || reason == AbortReason.Deadline && touched > 0;
            var outcome = done ? RunOutcome.Completed
                : reason is AbortReason.UserCancel or AbortReason.Deadline ? RunOutcome.Cancelled : RunOutcome.AbortedBySafety;
            var m = new List<Measurement>();
            if (outcome == RunOutcome.Completed && writeSec > 0 && readSec > 0)
            {
                m.Add(Measurement.Ok("memory.write_bandwidth", "bytes/s", touched / writeSec));
                m.Add(Measurement.Ok("memory.verify_read_bandwidth", "bytes/s", touched / readSec));
            }
            else m.Add(Measurement.Cancelled("memory.bandwidth", "bytes/s", reason.ToString()));
            return new("memory", outcome, reason, sw.Elapsed, errors, m, $"bytes={bytes}; passes={passes}");
        }
        catch (OutOfMemoryException)
        {
            return new("memory", RunOutcome.Failed, AbortReason.LowMemory, sw.Elapsed, errors, [], "AllocationFailed");
        }
        finally { if (p != null) NativeMemory.AlignedFree(p); }
    }

    private static ulong Mix(ulong z)
    {
        z += 0x9E3779B97F4A7C15UL;
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
        return z ^ (z >> 31);
    }
}
