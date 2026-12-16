// Passive provider containment: assign this dedicated worker before starting any provider.
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace PcInsight {
    public static class PassiveProviderJob {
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
        private static extern bool SetInformationJobObject(SafeFileHandle job, int infoClass, ref ExtendedLimits info, uint size);
        [DllImport("kernel32.dll", SetLastError=true)]
        private static extern bool AssignProcessToJobObject(SafeFileHandle job, IntPtr process);
        [DllImport("kernel32.dll", SetLastError=true)]
        private static extern bool IsProcessInJob(IntPtr process, SafeFileHandle job, out bool result);
        [DllImport("kernel32.dll")]
        private static extern IntPtr GetCurrentProcess();
        // Retain until this dedicated worker exits; never close while collecting.
        private static IntPtr retained;
        public static bool ConfirmAttached() {
            if(retained==IntPtr.Zero) return false;
            using(var handle=new SafeFileHandle(retained,false)) {
                bool member;
                return IsProcessInJob(GetCurrentProcess(),handle,out member) && member;
            }
        }
        public static void AttachDedicatedWorker() {
            if(!Environment.Is64BitProcess || retained != IntPtr.Zero) throw new InvalidOperationException("Unexpected worker state.");
            var job=CreateJobObject(IntPtr.Zero,null);
            if(job.IsInvalid) { int error=Marshal.GetLastWin32Error(); job.Dispose(); throw new Win32Exception(error); }
            var limits=new ExtendedLimits();
            limits.BasicLimitInformation.LimitFlags=0x00002000; // KILL_ON_JOB_CLOSE; no breakaway.
            if(!SetInformationJobObject(job,9,ref limits,(uint)Marshal.SizeOf(typeof(ExtendedLimits)))) {
                int error=Marshal.GetLastWin32Error(); job.Dispose(); throw new Win32Exception(error);
            }
            if(!AssignProcessToJobObject(job,GetCurrentProcess())) {
                int error=Marshal.GetLastWin32Error(); job.Dispose(); throw new Win32Exception(error);
            }
            // Transfer ownership to the OS process lifetime; managed finalization must not
            // close the job prematurely during normal process shutdown.
            retained=job.DangerousGetHandle();
            bool member=false;
            bool checkedMembership=false;
            try { checkedMembership=IsProcessInJob(GetCurrentProcess(),job,out member); }
            finally { job.SetHandleAsInvalid(); job.Dispose(); }
            if(!checkedMembership || !member)
                throw new InvalidOperationException("Worker job membership not confirmed.");
        }
    }
}
