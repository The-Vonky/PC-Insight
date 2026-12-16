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
public sealed class LhmSensors : ITelemetrySource, IDisposable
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

    public double? ReadCpuTemperatureC() => ReadMax(h => h.HardwareType == HardwareType.Cpu);

    public double? ReadGpuTemperatureC() =>
        ReadMax(h => h.HardwareType is HardwareType.GpuAmd or HardwareType.GpuNvidia or HardwareType.GpuIntel);

    /// <summary>Watchdog temperature: requires a real CPU reading (see TemperatureAggregator). Null otherwise, never 0.</summary>
    public double? ReadMaxTemperatureC() => TemperatureAggregator.Combine(ReadCpuTemperatureC(), ReadGpuTemperatureC());

    /// <summary>One pass: CPU/GPU temperature (combined per TemperatureAggregator), mean CPU core clock, package power.</summary>
    public TelemetrySample ReadSample()
    {
        if (!_open) return new(null, null, null);
        double? cpu = null, gpu = null, power = null; var clocks = new List<double>();
        lock (_lock)
            foreach (var hw in _pc.Hardware)
            {
                bool isCpu = hw.HardwareType == HardwareType.Cpu;
                bool isGpu = hw.HardwareType is HardwareType.GpuAmd or HardwareType.GpuNvidia or HardwareType.GpuIntel;
                if (!isCpu && !isGpu) continue;
                hw.Update();
                foreach (var s in hw.Sensors)
                {
                    if (s.Value is not float v || !float.IsFinite(v) || v <= 0) continue;
                    if (s.SensorType == SensorType.Temperature && !IsDerivedTemperature(s.Name))
                    {
                        if (isCpu) cpu = cpu is double c && c > v ? c : v; else gpu = gpu is double g && g > v ? g : v;
                    }
                    else if (isCpu && s.SensorType == SensorType.Clock && s.Name.StartsWith("CPU Core", StringComparison.OrdinalIgnoreCase)) clocks.Add(v);
                    else if (isCpu && s.SensorType == SensorType.Power && s.Name.Equals("CPU Package", StringComparison.OrdinalIgnoreCase)) power = v;
                }
            }
        return new(TemperatureAggregator.Combine(cpu, gpu), clocks.Count > 0 ? clocks.Average() : null, power);
    }

    private double? ReadMax(Func<IHardware, bool> pick)
    {
        if (!_open) return null;
        double? max = null;
        lock (_lock)
            foreach (var hw in _pc.Hardware)
            {
                if (!pick(hw)) continue;
                hw.Update();
                foreach (var s in hw.Sensors)
                    if (s.SensorType == SensorType.Temperature && !IsDerivedTemperature(s.Name) && s.Value is float v && float.IsFinite(v) && v > 0)
                        max = max is double m && m > v ? m : v;
            }
        return max;
    }

    /// <summary>"Distance to TjMax" and TjMax limits are Temperature-typed but are not die temperatures; using them
    /// as the max would inflate the peak when the CPU is cool.</summary>
    internal static bool IsDerivedTemperature(string name) =>
        name.Contains("Distance", StringComparison.OrdinalIgnoreCase) ||
        name.Contains("TjMax", StringComparison.OrdinalIgnoreCase) ||
        name.Contains("Tj Max", StringComparison.OrdinalIgnoreCase);

    public void Dispose() { if (_open) { try { _pc.Close(); } catch { } _open = false; } }
}
