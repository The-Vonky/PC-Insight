using System.Runtime.Versioning;
using LibreHardwareMonitor.Hardware;
using PCInsight.Core;

namespace PCInsight.Collectors.Windows;

public sealed record SensorReading(string Hardware, string Name, string Type, float? Value);

/// <summary>
/// Hardware sensors via LibreHardwareMonitor (MPL-2.0). Reading CPU package temperature needs elevation and
/// a kernel driver, so this is strictly opt-in and never installed implicitly (ADR-001). Ownership of the
/// driver lifetime is this object's: Dispose unloads it.
/// </summary>
[SupportedOSPlatform("windows")]
public sealed class LhmSensors : ITemperatureSource, IDisposable
{
    private readonly Computer _pc = new()
    {
        IsCpuEnabled = true, IsGpuEnabled = true, IsMemoryEnabled = true,
        IsMotherboardEnabled = true, IsStorageEnabled = true, IsBatteryEnabled = true
    };
    private readonly object _lock = new();
    private bool _open;

    public bool TryOpen()
    {
        try { _pc.Open(); _open = true; return true; } catch { return false; }
    }

    public IReadOnlyList<SensorReading> ReadAll()
    {
        var list = new List<SensorReading>();
        if (!_open) return list;
        lock (_lock) foreach (var hw in _pc.Hardware) Walk(hw, list);
        return list;
    }

    private static void Walk(IHardware hw, List<SensorReading> into)
    {
        hw.Update();
        foreach (var s in hw.Sensors) into.Add(new(hw.Name, s.Name, s.SensorType.ToString(), s.Value));
        foreach (var sub in hw.SubHardware) Walk(sub, into);
    }

    /// <summary>Hottest CPU/GPU temperature sensor. Null when none reports (never 0).</summary>
    public double? ReadMaxTemperatureC()
    {
        if (!_open) return null;
        double? max = null;
        lock (_lock)
            foreach (var hw in _pc.Hardware)
            {
                if (hw.HardwareType is not (HardwareType.Cpu or HardwareType.GpuAmd or HardwareType.GpuNvidia or HardwareType.GpuIntel)) continue;
                hw.Update();
                foreach (var s in hw.Sensors)
                    if (s.SensorType == SensorType.Temperature && s.Value is float v && float.IsFinite(v) && v > 0)
                        max = max is double m && m > v ? m : v;
            }
        return max;
    }

    public void Dispose() { if (_open) { try { _pc.Close(); } catch { } _open = false; } }
}
