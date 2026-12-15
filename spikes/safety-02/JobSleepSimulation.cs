// Windows Job Object simulation; fixed sleeping child, no real workload.
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace PcInsight {
    public static class JobSleepSimulation {
        [StructLayout(LayoutKind.Sequential)]
        private struct BasicLimits {
            public long PerProcessUserTimeLimit, PerJobUserTimeLimit;
            public uint LimitFlags;
            public UIntPtr MinimumWorkingSetSize, MaximumWorkingSetSize;
            public uint ActiveProcessLimit;
            public UIntPtr Affinity;
            public uint PriorityClass, SchedulingClass;
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct IoCounters {
            public ulong ReadOperationCount, WriteOperationCount, OtherOperationCount;
            public ulong ReadTransferCount, WriteTransferCount, OtherTransferCount;
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct ExtendedLimits {
            public BasicLimits BasicLimitInformation;
            public IoCounters IoInfo;
            public UIntPtr ProcessMemoryLimit, JobMemoryLimit, PeakProcessMemoryUsed, PeakJobMemoryUsed;
        }
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        private static extern SafeFileHandle CreateJobObject(IntPtr attributes, string name);
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SetInformationJobObject(SafeFileHandle job, int informationClass, ref ExtendedLimits info, uint size);
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool AssignProcessToJobObject(SafeFileHandle job, IntPtr process);

        public static void Run() {
            if (!Console.IsInputRedirected) throw new InvalidOperationException("Test harness required.");
            Process child=null;
            bool assigned=false;
            using (SafeFileHandle job=CreateJobObject(IntPtr.Zero,null)) {
                if(job.IsInvalid) throw new Win32Exception(Marshal.GetLastWin32Error());
                var limits=new ExtendedLimits();
                limits.BasicLimitInformation.LimitFlags=0x00002000; // KILL_ON_JOB_CLOSE
                if(!SetInformationJobObject(job,9,ref limits,(uint)Marshal.SizeOf(typeof(ExtendedLimits))))
                    throw new Win32Exception(Marshal.GetLastWin32Error());
                try {
                    var si=new ProcessStartInfo();
                    si.FileName=Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe");
                    si.Arguments="-NoLogo -NoProfile -NonInteractive -Command \"Start-Sleep -Seconds 30\"";
                    si.UseShellExecute=false;
                    si.CreateNoWindow=true;
                    child=Process.Start(si);
                    if(child==null) throw new InvalidOperationException("Child did not start.");
                    if(!AssignProcessToJobObject(job,child.Handle)) throw new Win32Exception(Marshal.GetLastWin32Error());
                    assigned=true;
                    Console.WriteLine("READY "+child.Id);
                    Console.Out.Flush();
                    Console.ReadLine(); // harness closes the pipe for graceful completion
                } finally {
                    if(child!=null) {
                        if(!assigned) { try { if(!child.HasExited) child.Kill(); } catch {} }
                        child.Dispose();
                    }
                }
            }
        }
    }
}
