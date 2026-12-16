using System.Diagnostics;
using System.Runtime.CompilerServices;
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
            (double W, double R, double C, int T)? bw = null;
            if (!ct.IsCancellationRequested) bw = Bandwidth(p, bytes, ct);
            sw.Stop();
            var reason = guard.Reason;
            bool done = !ct.IsCancellationRequested || reason == AbortReason.Deadline && touched > 0;
            var outcome = done ? RunOutcome.Completed
                : reason is AbortReason.UserCancel or AbortReason.Deadline ? RunOutcome.Cancelled : RunOutcome.AbortedBySafety;
            var m = new List<Measurement>();
            if (outcome == RunOutcome.Completed && writeSec > 0 && readSec > 0)
            {
                const string note = "Inclui a geracao do padrao de teste; NAO e a largura de banda da RAM.";
                m.Add(new("memory.pattern_write_throughput", "bytes/s", touched / writeSec, MeasurementState.Measured, note));
                m.Add(new("memory.pattern_verify_throughput", "bytes/s", touched / readSec, MeasurementState.Measured, note));
                if (bw is var (bwW, bwR, bwC, bwT))
                {
                    string n2 = $"multi-thread ({bwT} threads), melhor de 3; copia conta leitura+escrita";
                    m.Add(new("memory.bandwidth_write", "bytes/s", bwW, MeasurementState.Measured, n2));
                    m.Add(new("memory.bandwidth_read", "bytes/s", bwR, MeasurementState.Measured, n2));
                    m.Add(new("memory.bandwidth_copy", "bytes/s", bwC, MeasurementState.Measured, n2));
                }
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

    private static ulong _sink;

    /// <summary>Streaming bandwidth: memset-style write, vectorized read, memcpy; threads split the buffer; best of 3.</summary>
    private static (double W, double R, double C, int T)? Bandwidth(ulong* p, long bytes, CancellationToken ct)
    {
        int threads = Math.Clamp(Environment.ProcessorCount, 1, 64);
        long slice = Math.Min(bytes / threads / 128 * 128, 1L << 30);   // multiple of 128; at most 1 GiB per thread
        if (slice < 1024 * 1024) return null;
        nint baseAddr = (nint)p;
        double bestW = 0, bestR = 0, bestC = 0;
        var opts = new ParallelOptions { MaxDegreeOfParallelism = threads, CancellationToken = ct };
        try
        {
            for (int rep = 0; rep < 3; rep++)
            {
                var t = Stopwatch.GetTimestamp();
                Parallel.For(0, threads, opts, i => new Span<byte>((void*)(baseAddr + (nint)(i * slice)), (int)Math.Min(slice, int.MaxValue)).Fill(0xA5));
                bestW = Math.Max(bestW, threads * slice / Stopwatch.GetElapsedTime(t).TotalSeconds);

                t = Stopwatch.GetTimestamp();
                Parallel.For(0, threads, opts, i =>
                {
                    var sp = new ReadOnlySpan<ulong>((void*)(baseAddr + (nint)(i * slice)), (int)(slice / 8));
                    var acc = System.Numerics.Vector<ulong>.Zero; int vw = System.Numerics.Vector<ulong>.Count, j = 0;
                    for (; j <= sp.Length - vw; j += vw) acc += new System.Numerics.Vector<ulong>(sp.Slice(j, vw));
                    Interlocked.Add(ref Unsafe.As<ulong, long>(ref _sink), (long)System.Numerics.Vector.Sum(acc));
                });
                bestR = Math.Max(bestR, threads * slice / Stopwatch.GetElapsedTime(t).TotalSeconds);

                t = Stopwatch.GetTimestamp();
                Parallel.For(0, threads, opts, i =>
                {
                    byte* s0 = (byte*)(baseAddr + (nint)(i * slice));
                    Buffer.MemoryCopy(s0, s0 + slice / 2, slice / 2, slice / 2);
                });
                bestC = Math.Max(bestC, threads * slice / Stopwatch.GetElapsedTime(t).TotalSeconds);   // read+write of slice/2 each
            }
        }
        catch (OperationCanceledException) { return null; }
        return (bestW, bestR, bestC, threads);
    }

    private static ulong Mix(ulong z)
    {
        z += 0x9E3779B97F4A7C15UL;
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
        return z ^ (z >> 31);
    }
}
