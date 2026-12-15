// Atomic Job Object descendant simulation; fixed sleeping process tree only.
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace PcInsight {
    public static class DescendantJobSimulation {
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
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        private struct StartupInfo {
            public uint cb;
            public IntPtr reserved, desktop, title;
            public uint x,y,xSize,ySize,xChars,yChars,fill,flags;
            public ushort showWindow,reserved2;
            public IntPtr reservedBytes,stdInput,stdOutput,stdError;
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct StartupInfoEx {
            public StartupInfo StartupInfo;
            public IntPtr AttributeList;
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct ProcessInfo {
            public IntPtr Process,Thread;
            public uint ProcessId,ThreadId;
        }
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool InitializeProcThreadAttributeList(IntPtr list,int count,uint flags,ref UIntPtr size);
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool UpdateProcThreadAttribute(IntPtr list,uint flags,UIntPtr attr,IntPtr value,UIntPtr size,IntPtr previous,IntPtr returned);
        [DllImport("kernel32.dll")]
        private static extern void DeleteProcThreadAttributeList(IntPtr list);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true, ExactSpelling=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CreateProcessW(string application,StringBuilder command,IntPtr processAttributes,IntPtr threadAttributes,
            [MarshalAs(UnmanagedType.Bool)] bool inheritHandles,uint flags,IntPtr environment,string currentDirectory,ref StartupInfoEx startup,out ProcessInfo info);
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool IsProcessInJob(IntPtr process,SafeFileHandle job,[MarshalAs(UnmanagedType.Bool)] out bool result);
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CloseHandle(IntPtr handle);
        [DllImport("kernel32.dll", SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool QueryInformationJobObject(SafeFileHandle job,int informationClass,IntPtr info,uint size,out uint returned);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true, SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool QueryFullProcessImageNameW(IntPtr process,uint flags,StringBuilder image,ref uint size);
        public static string GetProcessImagePath(IntPtr process) {
            if(process==IntPtr.Zero) throw new ArgumentException("Invalid process handle.");
            var image=new StringBuilder(32768);
            uint size=(uint)image.Capacity;
            if(!QueryFullProcessImageNameW(process,0,image,ref size))
                throw new Win32Exception(Marshal.GetLastWin32Error(),"QueryFullProcessImageNameW failed.");
            if(size==0 || size>=image.Capacity || String.IsNullOrWhiteSpace(image.ToString()))
                throw new InvalidOperationException("Empty or invalid executable image path.");
            return image.ToString();
        }
        private static string WaitForTree(SafeFileHandle job,uint directId,string expectedExe) {
            const int maxMembers=8;
            int size=8+maxMembers*IntPtr.Size;
            IntPtr buffer=Marshal.AllocHGlobal(size);
            string consoleExe=Path.Combine(Environment.SystemDirectory,"conhost.exe");
            try {
                var watch=Stopwatch.StartNew();
                string previous=null;
                long stableSince=0;
                while(watch.ElapsedMilliseconds<10000) {
                    uint returned;
                    if(!QueryInformationJobObject(job,3,buffer,(uint)size,out returned))
                        throw new Win32Exception(Marshal.GetLastWin32Error());
                    int assigned=Marshal.ReadInt32(buffer,0);
                    int listed=Marshal.ReadInt32(buffer,4);
                    if(assigned<1 || assigned>maxMembers || listed<1 || listed>maxMembers || assigned!=listed)
                        throw new InvalidOperationException("Incomplete or unexpected job member count.");
                    var seen=new System.Collections.Generic.HashSet<int>();
                    var auxiliaries=new System.Collections.Generic.List<int>();
                    int descendant=0;
                    bool directFound=false;
                    for(int i=0;i<listed;i++) {
                        long raw=Marshal.ReadIntPtr(buffer,8+i*IntPtr.Size).ToInt64();
                        if(raw<=0 || raw>int.MaxValue || !seen.Add((int)raw))
                            throw new InvalidOperationException("Invalid job member identity.");
                        int id=(int)raw;
                        using(var candidate=Process.GetProcessById(id)) {
                            if(candidate.HasExited) throw new InvalidOperationException("Job member exited before verification.");
                            bool member;
                            if(!IsProcessInJob(candidate.Handle,job,out member) || !member)
                                throw new InvalidOperationException("Job membership not confirmed.");
                            string image=GetProcessImagePath(candidate.Handle);
                            if(String.Equals(image,expectedExe,StringComparison.OrdinalIgnoreCase)) {
                                if(id==directId) directFound=true;
                                else {
                                    if(descendant!=0) throw new InvalidOperationException("Unexpected extra PowerShell member.");
                                    descendant=id;
                                }
                            } else if(id!=directId && String.Equals(image,consoleExe,StringComparison.OrdinalIgnoreCase)) {
                                auxiliaries.Add(id);
                            } else throw new InvalidOperationException("Unexpected job member image: "+Path.GetFileName(image));
                        }
                    }
                    if(!directFound) throw new InvalidOperationException("Direct worker missing.");
                    if(descendant!=0) {
                        auxiliaries.Sort();
                        string snapshot=directId+" "+descendant;
                        foreach(int id in auxiliaries) snapshot+=" "+id;
                        if(snapshot!=previous) { previous=snapshot; stableSince=watch.ElapsedMilliseconds; }
                        else if(watch.ElapsedMilliseconds-stableSince>=300) return snapshot;
                    } else previous=null;
                    System.Threading.Thread.Sleep(50);
                }
                throw new TimeoutException("Both expected PowerShell workers not observed.");
            } finally { Marshal.FreeHGlobal(buffer); }
        }
        public static void Run(string scriptDirectory) {
            if(!Console.IsInputRedirected || !Environment.Is64BitProcess) throw new InvalidOperationException("64-bit test harness required.");
            using(SafeFileHandle job=CreateJobObject(IntPtr.Zero,null)) {
                if(job.IsInvalid) throw new Win32Exception(Marshal.GetLastWin32Error());
                var limits=new ExtendedLimits();
                limits.BasicLimitInformation.LimitFlags=0x00002000;
                if(!SetInformationJobObject(job,9,ref limits,(uint)Marshal.SizeOf(typeof(ExtendedLimits)))) throw new Win32Exception(Marshal.GetLastWin32Error());
                IntPtr list=IntPtr.Zero,value=IntPtr.Zero;
                bool initialized=false;
                ProcessInfo pi=new ProcessInfo();
                try {
                    UIntPtr size=UIntPtr.Zero;
                    bool sizing=InitializeProcThreadAttributeList(IntPtr.Zero,1,0,ref size);
                    int error=Marshal.GetLastWin32Error();
                    if(sizing || error!=122 || size.ToUInt64()==0 || size.ToUInt64()>1048576) throw new InvalidOperationException("Unexpected attribute sizing.");
                    list=Marshal.AllocHGlobal((int)size.ToUInt64());
                    if(!InitializeProcThreadAttributeList(list,1,0,ref size)) throw new Win32Exception(Marshal.GetLastWin32Error());
                    initialized=true;
                    value=Marshal.AllocHGlobal(IntPtr.Size);
                    Marshal.WriteIntPtr(value,job.DangerousGetHandle());
                    // PROC_THREAD_ATTRIBUTE_JOB_LIST; one job handle, valid until list deletion.
                    if(!UpdateProcThreadAttribute(list,0,new UIntPtr(0x0002000D),value,new UIntPtr((uint)IntPtr.Size),IntPtr.Zero,IntPtr.Zero))
                        throw new Win32Exception(Marshal.GetLastWin32Error());
                    var startup=new StartupInfoEx();
                    startup.StartupInfo.cb=(uint)Marshal.SizeOf(typeof(StartupInfoEx));
                    startup.AttributeList=list;
                    string exe=Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe");
                    // Use the visible, fixed fixture script, not Start-Process or an encoded command.
                    string fixture=Path.GetFullPath(Path.Combine(scriptDirectory,"Sleep-Tree.ps1"));
                    if(!File.Exists(fixture)) throw new FileNotFoundException("Missing tree fixture.");
                    var command=new StringBuilder("\""+exe+"\" -NoLogo -NoProfile -NonInteractive -File \""+fixture+"\"");
                    // EXTENDED_STARTUPINFO_PRESENT | CREATE_NO_WINDOW. No fallback to uncontained creation.
                    if(!CreateProcessW(exe,command,IntPtr.Zero,IntPtr.Zero,false,0x08080000,IntPtr.Zero,Environment.SystemDirectory,ref startup,out pi))
                        throw new Win32Exception(Marshal.GetLastWin32Error());
                    bool inJob;
                    if(!IsProcessInJob(pi.Process,job,out inJob) || !inJob) throw new InvalidOperationException("Job membership not confirmed.");
                    string members=WaitForTree(job,pi.ProcessId,exe);
                    Console.WriteLine("READY "+members);
                    Console.Out.Flush();
                    Console.ReadLine();
                } finally {
                    if(pi.Thread!=IntPtr.Zero) CloseHandle(pi.Thread);
                    if(pi.Process!=IntPtr.Zero) CloseHandle(pi.Process);
                    if(initialized) DeleteProcThreadAttributeList(list);
                    if(value!=IntPtr.Zero) Marshal.FreeHGlobal(value);
                    if(list!=IntPtr.Zero) Marshal.FreeHGlobal(list);
                }
            }
        }
    }
}
