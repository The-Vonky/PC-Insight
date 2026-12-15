// Narrow AMD ADL2 Overdrive 5 read-only probe. No fan/clock/power setters.
// API layout and temperature units cross-checked against LibreHardwareMonitor v0.9.6.
// No third-party source file or binary copied.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;

namespace PcInsight {
    public static class AmdThermal {
        private const string Dll = "atiadlxx.dll";
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate IntPtr Alloc(int size);
        private static readonly Alloc Allocate = Marshal.AllocHGlobal;
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
        private struct Adapter {
            public int Size, AdapterIndex;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string UDID;
            public int Bus, Device, Function, Vendor;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string Name;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string Display;
            public int Present, Exist;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string DriverPath;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string DriverPathExt;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string Pnp;
            public int OsDisplayIndex;
        }
        [StructLayout(LayoutKind.Sequential)]
        private struct Temperature { public int Size, MilliCelsius; }
        [DllImport(Dll, CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int ADL2_Main_Control_Create(Alloc alloc, int connected, ref IntPtr context);
        [DllImport(Dll, CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int ADL2_Main_Control_Destroy(IntPtr context);
        [DllImport(Dll, CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int ADL2_Adapter_NumberOfAdapters_Get(IntPtr context, ref int count);
        [DllImport(Dll, CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int ADL2_Adapter_AdapterInfo_Get(IntPtr context, IntPtr info, int bytes);
        [DllImport(Dll, CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int ADL2_Overdrive_Caps(IntPtr context,int index,ref int supported,ref int enabled,ref int version);
        [DllImport(Dll, CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        private static extern int ADL2_Overdrive5_Temperature_Get(IntPtr context,int index,int controller,ref Temperature temp);

        public sealed class Reading {
            public int Ordinal { get; set; }
            public int? PciGroupHint { get; set; }
            public string Status { get; set; }
            public string Reason { get; set; }
            public int? AdlCode { get; set; }
            public int? OverdriveVersion { get; set; }
            public double? TemperatureC { get; set; }
        }

        public static Reading[] Read() {
            var results = new List<Reading>();
            IntPtr ctx=IntPtr.Zero, buffer=IntPtr.Zero;
            bool created=false;
            try {
                int rc=ADL2_Main_Control_Create(Allocate,1,ref ctx);
                if(rc!=0 || ctx==IntPtr.Zero) return new[]{new Reading{Status="Unavailable",Reason="ContextCreateFailed",AdlCode=rc}};
                created=true;
                int count=0;
                rc=ADL2_Adapter_NumberOfAdapters_Get(ctx,ref count);
                if(rc!=0 || count<1 || count>32) return new[]{new Reading{Status="Unavailable",Reason="AdapterEnumerationFailed",AdlCode=rc}};
                int size=Marshal.SizeOf(typeof(Adapter));
                int total=checked(size*count);
                buffer=Marshal.AllocHGlobal(total);
                Marshal.Copy(new byte[total],0,buffer,total);
                for(int i=0;i<count;i++) Marshal.WriteInt32(buffer,i*size,size);
                rc=ADL2_Adapter_AdapterInfo_Get(ctx,buffer,total);
                if(rc!=0) return new[]{new Reading{Status="Unavailable",Reason="AdapterInfoFailed",AdlCode=rc}};
                var seen=new HashSet<int>();
                var pciGroups=new Dictionary<string,int>();
                for(int i=0;i<count;i++) {
                    var a=(Adapter)Marshal.PtrToStructure(IntPtr.Add(buffer,i*size),typeof(Adapter));
                    if(a.AdapterIndex<0 || !Regex.IsMatch(a.UDID??"",@"PCI_VEN_1002(?:&|$)",RegexOptions.IgnoreCase) || !seen.Add(a.AdapterIndex)) continue;
                    var row=new Reading{Ordinal=results.Count+1,Status="Unavailable"};
                    // Session-local grouping hint only. No raw PCI coordinates or persistent IDs emitted.
                    // Reject all-zero location (ambiguous placeholder); do not infer Windows adapter mapping.
                    if(a.Bus>=0 && a.Bus<=255 && a.Device>=0 && a.Device<=31 && a.Function>=0 && a.Function<=7
                        && (a.Bus!=0 || a.Device!=0 || a.Function!=0)) {
                        string key=a.Bus+":"+a.Device+":"+a.Function;
                        int group;
                        if(!pciGroups.TryGetValue(key,out group)) {
                            group=pciGroups.Count+1;
                            pciGroups.Add(key,group);
                        }
                        row.PciGroupHint=group;
                    }
                    int supported=0,enabled=0,version=0;
                    rc=ADL2_Overdrive_Caps(ctx,a.AdapterIndex,ref supported,ref enabled,ref version);
                    row.AdlCode=rc;
                    if(rc==0) row.OverdriveVersion=version;
                    if(rc!=0 || supported!=1 || version!=5) row.Reason="Overdrive5NotConfirmed";
                    else {
                        var temp=new Temperature{Size=Marshal.SizeOf(typeof(Temperature)),MilliCelsius=int.MinValue};
                        rc=ADL2_Overdrive5_Temperature_Get(ctx,a.AdapterIndex,0,ref temp);
                        row.AdlCode=rc;
                        double c=temp.MilliCelsius/1000.0;
                        if(rc==0 && c>=-40 && c<=150) {row.Status="Reported";row.TemperatureC=c;}
                        else row.Reason="TemperatureUnavailable";
                    }
                    results.Add(row);
                }
                if(results.Count==0) results.Add(new Reading{Status="Unavailable",Reason="NoConfirmedAmdAdapters"});
                return results.ToArray();
            } finally {
                if(buffer!=IntPtr.Zero) Marshal.FreeHGlobal(buffer);
                if(created) ADL2_Main_Control_Destroy(ctx);
                GC.KeepAlive(Allocate);
            }
        }
    }
}
