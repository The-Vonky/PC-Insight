using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
using PCInsight.Core;

namespace PCInsight.Engines;

/// <summary>
/// File-level storage benchmark with data verification. Writes only one temporary file inside the chosen
/// directory (never raw disk), keeps free space above the policy floor, and always deletes the file.
/// On Windows the cache is bypassed (FILE_FLAG_NO_BUFFERING|WRITE_THROUGH); elsewhere results may be cache-assisted.
/// </summary>
public static unsafe class DiskEngine
{
    private const FileOptions NoBuffering = (FileOptions)0x20000000;
    private const int Block = 1024 * 1024, Small = 4096;

    public static long MaxTestBytes(long freeBytes, long totalBytes, SafetyPolicy p)
    {
        if (freeBytes <= 0 || totalBytes <= 0) return 0;
        long floor = (long)(totalBytes * p.MinFreeDiskFractionAfter);
        long usable = freeBytes - floor;
        return usable < 64L * 1024 * 1024 ? 0 : usable;
    }

    public static EngineResult Run(string directory, long sizeBytes, SafetyGuard guard, SafetyPolicy policy, int randomOps = 4096)
    {
        var sw = Stopwatch.StartNew();
        EngineResult Refuse(string why) => new("disk", RunOutcome.Refused, AbortReason.None, sw.Elapsed, 0, [], why);
        if (!Directory.Exists(directory)) return Refuse("DirectoryMissing");
        sizeBytes = sizeBytes / Block * Block;
        if (sizeBytes < 16L * Block) return Refuse("SizeTooSmall");
        var drive = new DriveInfo(Path.GetPathRoot(Path.GetFullPath(directory))!);
        if (sizeBytes > MaxTestBytes(drive.AvailableFreeSpace, drive.TotalSize, policy)) return Refuse("InsufficientFreeSpace");

        string path = Path.Combine(directory, $".pcinsight-{Guid.NewGuid():N}.tmp");
        bool bypass = OperatingSystem.IsWindows();
        var opts = FileOptions.WriteThrough | (bypass ? NoBuffering : FileOptions.None);
        var ct = guard.Token;
        long errors = 0;
        var m = new List<Measurement>();
        byte* buf = (byte*)NativeMemory.AlignedAlloc(Block, 4096);
        byte* rbuf = (byte*)NativeMemory.AlignedAlloc(Block, 4096);
        try
        {
            using var h = File.OpenHandle(path, FileMode.CreateNew, FileAccess.ReadWrite, FileShare.None, opts, sizeBytes);
            // Sequential write
            long blocks = sizeBytes / Block;
            long ioTicks = 0;   // only the I/O calls are timed, never pattern generation or verification
            for (long b = 0; b < blocks && !ct.IsCancellationRequested; b++)
            {
                Fill(buf, Block, (ulong)b);
                long t1 = Stopwatch.GetTimestamp();
                RandomAccess.Write(h, new ReadOnlySpan<byte>(buf, Block), b * Block);
                ioTicks += Stopwatch.GetTimestamp() - t1;
            }
            long tf = Stopwatch.GetTimestamp();
            RandomAccess.FlushToDisk(h);
            ioTicks += Stopwatch.GetTimestamp() - tf;
            double wSec = ioTicks / (double)Stopwatch.Frequency;
            if (ct.IsCancellationRequested) return Finish("seq-write");
            m.Add(Measurement.Ok("disk.seq_write", "bytes/s", sizeBytes / wSec));

            // Sequential read + verify (verification is outside the timed region)
            ioTicks = 0;
            for (long b = 0; b < blocks && !ct.IsCancellationRequested; b++)
            {
                long t1 = Stopwatch.GetTimestamp();
                int n = RandomAccess.Read(h, new Span<byte>(rbuf, Block), b * Block);
                ioTicks += Stopwatch.GetTimestamp() - t1;
                if (n != Block) { errors++; continue; }
                Fill(buf, Block, (ulong)b);
                if (new ReadOnlySpan<byte>(buf, Block).SequenceEqual(new ReadOnlySpan<byte>(rbuf, Block)) == false) errors++;
            }
            double rSec = ioTicks / (double)Stopwatch.Frequency;
            if (ct.IsCancellationRequested) return Finish("seq-read");
            m.Add(Measurement.Ok("disk.seq_read_verified", "bytes/s", sizeBytes / rSec));

            // Random 4K reads QD1 (latency)
            var rng = new Random(12345);
            var lat = new List<double>(randomOps);
            long smallBlocks = sizeBytes / Small;
            for (int i = 0; i < randomOps && !ct.IsCancellationRequested; i++)
            {
                long off = rng.NextInt64(smallBlocks) * Small;
                var s = Stopwatch.GetTimestamp();
                int n = RandomAccess.Read(h, new Span<byte>(rbuf, Small), off);
                lat.Add(Stopwatch.GetElapsedTime(s).TotalMilliseconds);
                if (n != Small) errors++;
            }
            if (ct.IsCancellationRequested) return Finish("random-read");
            lat.Sort();
            double total = lat.Sum() / 1000.0;
            m.Add(Measurement.Ok("disk.rand_read_4k_iops_qd1", "iops", lat.Count / total));
            m.Add(Measurement.Ok("disk.rand_read_4k_latency_p50", "ms", lat[lat.Count / 2]));
            m.Add(Measurement.Ok("disk.rand_read_4k_latency_p99", "ms", lat[(int)(lat.Count * 0.99)]));
            sw.Stop();
            return new("disk", RunOutcome.Completed, guard.Reason, sw.Elapsed, errors, m,
                $"bytes={sizeBytes}; cacheBypass={bypass}");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            return new("disk", RunOutcome.Failed, AbortReason.EngineError, sw.Elapsed, errors, m, ex.GetType().Name);
        }
        finally
        {
            NativeMemory.AlignedFree(buf); NativeMemory.AlignedFree(rbuf);
            try { File.Delete(path); } catch { }
        }

        EngineResult Finish(string stage)
        {
            var r = guard.Reason;
            m.Add(Measurement.Cancelled("disk." + stage, "bytes/s", r.ToString()));
            return new("disk", r is AbortReason.UserCancel or AbortReason.Deadline ? RunOutcome.Cancelled : RunOutcome.AbortedBySafety, r, sw.Elapsed, errors, m, stage);
        }
    }

    private static void Fill(byte* p, int len, ulong seed)
    {
        ulong x = seed * 0x9E3779B97F4A7C15UL + 1;
        var w = (ulong*)p;
        for (int i = 0; i < len / 8; i++) { x ^= x << 13; x ^= x >> 7; x ^= x << 17; w[i] = x; }
    }
}
