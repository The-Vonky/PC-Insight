using System.Management;
using System.Runtime.Versioning;
using PCInsight.Core;

namespace PCInsight.Collectors.Windows;

public sealed record DiskInfo(string Model, string? MediaType, string? BusType, double? SizeGiB, string? Health,
    double? TemperatureC, double? WearPercent, double? PowerOnHours, double? ReadErrorsUncorrected, double? WriteErrorsUncorrected,
    double? ReadLatencyMaxMs = null, double? WriteLatencyMaxMs = null, string? CounterSource = null);
public sealed record VolumeInfo(string Drive, double? SizeGiB, double? FreePercent, string? FileSystem, string Space);
public sealed record Inventory(
    Dictionary<string, object?> Cpu, Dictionary<string, object?> Os, double? RamTotalGiB, double? RamAvailableMiB,
    List<Dictionary<string, object?>> RamModules, List<Dictionary<string, object?>> Gpus,
    List<DiskInfo> Disks, List<VolumeInfo> Volumes, HealthFinding Battery, bool OnBatteryUnplugged);

/// <summary>Passive WMI/CIM inventory. Read-only; every probe is isolated so a failure never becomes a zero.</summary>
[SupportedOSPlatform("windows")]
public static class InventoryCollector
{
    public static Inventory Collect()
    {
        var cpu = First("root\\cimv2", "SELECT Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed,L2CacheSize,L3CacheSize FROM Win32_Processor");
        var os = First("root\\cimv2", "SELECT Caption,Version,BuildNumber,OSArchitecture,FreePhysicalMemory,TotalVisibleMemorySize FROM Win32_OperatingSystem");
        double? totalGiB = Num(os, "TotalVisibleMemorySize") is double t ? Math.Round(t / 1048576, 2) : null;
        double? availMiB = Num(os, "FreePhysicalMemory") is double f ? f / 1024 : null;
        var ram = Query("root\\cimv2", "SELECT Manufacturer,PartNumber,DeviceLocator,Capacity,Speed,ConfiguredClockSpeed FROM Win32_PhysicalMemory");
        var gpu = Query("root\\cimv2", "SELECT Name,DriverVersion,AdapterRAM FROM Win32_VideoController");

        var disks = new List<DiskInfo>();
        // MSFT_StorageReliabilityCounter is only reachable through its association with MSFT_PhysicalDisk
        // (direct enumeration returns nothing); this mirrors Get-PhysicalDisk | Get-StorageReliabilityCounter.
        try
        {
            using var ds = new ManagementObjectSearcher("root\\Microsoft\\Windows\\Storage",
                "SELECT * FROM MSFT_PhysicalDisk") { Options = { Timeout = TimeSpan.FromSeconds(15) } };
            foreach (ManagementObject d in ds.Get())
            {
                var props = new Dictionary<string, object?>();
                foreach (PropertyData pd in d.Properties) props[pd.Name] = pd.Value;
                Dictionary<string, object?>? c = null;
                string src = "Unavailable";
                var errs = new List<string>();
                static Dictionary<string, object?> ToDict(ManagementBaseObject o)
                {
                    var r = new Dictionary<string, object?>();
                    foreach (PropertyData pd in o.Properties) r[pd.Name] = pd.Value;
                    return r;
                }
                // Strategy 1: GetRelated (what Get-StorageReliabilityCounter does through CIM)
                try
                {
                    foreach (ManagementObject rc in d.GetRelated("MSFT_StorageReliabilityCounter")) { c = ToDict(rc); src = "GetRelated"; break; }
                    if (c is null) errs.Add("GetRelated:0 rows");
                }
                catch (Exception ex) { errs.Add($"GetRelated:{ex.GetType().Name}:{ex.Message}"); }
                // Strategy 2: explicit ASSOCIATORS OF query on the object path
                if (c is null)
                {
                    try
                    {
                        using var assoc = new ManagementObjectSearcher(d.Scope,
                            new ObjectQuery($"ASSOCIATORS OF {{{d.Path.RelativePath}}} WHERE ResultClass = MSFT_StorageReliabilityCounter"));
                        foreach (ManagementObject rc in assoc.Get()) { c = ToDict(rc); src = "AssociatorsOf"; break; }
                        if (c is null) errs.Add("AssociatorsOf:0 rows");
                    }
                    catch (Exception ex) { errs.Add($"AssociatorsOf:{ex.GetType().Name}:{ex.Message}"); }
                }
                // Strategy 3: enumerate counters and match by DeviceId
                if (c is null)
                {
                    try
                    {
                        var id = props.GetValueOrDefault("DeviceId")?.ToString();
                        using var all = new ManagementObjectSearcher(d.Scope, new ObjectQuery("SELECT * FROM MSFT_StorageReliabilityCounter"));
                        int n = 0;
                        foreach (ManagementObject rc in all.Get())
                        {
                            n++;
                            var cd = ToDict(rc);
                            if (id is not null && cd.GetValueOrDefault("DeviceId")?.ToString() == id) { c = cd; src = "DeviceIdMatch"; break; }
                        }
                        if (c is null) errs.Add($"DeviceIdMatch:{n} rows, id={id}");
                    }
                    catch (Exception ex) { errs.Add($"DeviceIdMatch:{ex.GetType().Name}:{ex.Message}"); }
                }
                if (c is null) src = "Unavailable | " + string.Join(" | ", errs);
                disks.Add(new(props.GetValueOrDefault("FriendlyName")?.ToString() ?? "?", MediaName(props.GetValueOrDefault("MediaType")),
                    BusName(props.GetValueOrDefault("BusType")), Num(props, "Size") is double sz ? Math.Round(sz / 1073741824, 2) : null,
                    HealthName(props.GetValueOrDefault("HealthStatus")),
                    Num(c, "Temperature"), Num(c, "Wear"), Num(c, "PowerOnHours"),
                    Num(c, "ReadErrorsUncorrected"), Num(c, "WriteErrorsUncorrected"),
                    Num(c, "ReadLatencyMax"), Num(c, "WriteLatencyMax"), src));
            }
        }
        catch (Exception) { /* storage namespace unavailable: no disks reported, never fabricated */ }

        var vols = new List<VolumeInfo>();
        foreach (var v in Query("root\\cimv2", "SELECT DeviceID,Size,FreeSpace,FileSystem FROM Win32_LogicalDisk WHERE DriveType=3"))
        {
            double? size = Num(v, "Size"), free = Num(v, "FreeSpace");
            double? pct = size is > 0 && free is not null ? Math.Round(100.0 * free.Value / size.Value, 1) : null;
            var prio = pct is null ? SpacePriority.Indeterminate : pct < 5 ? SpacePriority.High : pct < 10 ? SpacePriority.Investigate : SpacePriority.NoAlert;
            vols.Add(new(v["DeviceID"]?.ToString() ?? "?", size is null ? null : Math.Round(size.Value / 1073741824, 2), pct, v.GetValueOrDefault("FileSystem")?.ToString(), prio.ToString()));
        }

        var design = Num(First("root\\WMI", "SELECT DesignedCapacity FROM BatteryStaticData"), "DesignedCapacity");
        var full = Num(First("root\\WMI", "SELECT FullChargedCapacity FROM BatteryFullChargedCapacity"), "FullChargedCapacity");
        var cycles = Num(First("root\\WMI", "SELECT CycleCount FROM BatteryCycleCount"), "CycleCount");
        var bat = First("root\\cimv2", "SELECT BatteryStatus FROM Win32_Battery");
        // BatteryStatus 1 = discharging (unplugged)
        bool unplugged = Num(bat, "BatteryStatus") == 1;
        bool hasBattery = bat.Count > 0;
        var battery = hasBattery ? BatteryRules.Assess(design, full, cycles is null ? null : (int)cycles.Value)
            : new HealthFinding("Battery", HealthLevel.Unknown, "NoBattery", "Sem bateria detectada.");
        return new(cpu, os, totalGiB, availMiB, ram, gpu, disks, vols, battery, unplugged);
    }

    private static string? MediaName(object? v) => v is null ? null : Convert.ToInt32(v) switch { 3 => "HDD", 4 => "SSD", 5 => "SCM", 0 => "Unspecified", _ => "Unknown" };
    private static string? BusName(object? v) => v is null ? null : Convert.ToInt32(v) switch { 17 => "NVMe", 11 => "SATA", 7 => "USB", 8 => "RAID", 3 => "ATA", _ => "Other" };
    private static string? HealthName(object? v) => v is null ? null : Convert.ToInt32(v) switch { 0 => "Healthy", 1 => "Warning", 2 => "Unhealthy", _ => "Unknown" };

    private static double? Num(Dictionary<string, object?>? d, string key)
    {
        if (d is null || !d.TryGetValue(key, out var v) || v is null) return null;
        try { var n = Convert.ToDouble(v); return double.IsFinite(n) && n >= 0 ? n : null; } catch { return null; }
    }
    private static Dictionary<string, object?> First(string scope, string q) => Query(scope, q).FirstOrDefault() ?? new();

    private static List<Dictionary<string, object?>> Query(string scope, string q)
    {
        var rows = new List<Dictionary<string, object?>>();
        try
        {
            using var s = new ManagementObjectSearcher(scope, q) { Options = { Timeout = TimeSpan.FromSeconds(15) } };
            foreach (ManagementBaseObject o in s.Get())
            {
                var row = new Dictionary<string, object?>();
                foreach (PropertyData p in o.Properties) row[p.Name] = p.Value;
                rows.Add(row);
            }
        }
        catch (Exception) { /* probe unavailable: returns empty, caller reports Unknown */ }
        return rows;
    }
}
