namespace PCInsight.Core;

public enum HealthLevel { Unknown, Good, Watch, Warning, Critical }

public sealed record HealthFinding(string Component, HealthLevel Level, string Code, string Evidence);

public static class ThermalRules
{
    /// <summary>Generic reference bands for a sustained reading; null/invalid -> Unknown (never "Good").</summary>
    public static HealthLevel ClassifyCpuGpu(double? celsius) => celsius switch
    {
        null => HealthLevel.Unknown,
        double v when !double.IsFinite(v) || v < -40 || v > 150 => HealthLevel.Unknown,
        < 80 => HealthLevel.Good,
        < 90 => HealthLevel.Watch,
        < 95 => HealthLevel.Warning,
        _ => HealthLevel.Critical
    };

    public static HealthLevel ClassifyStorage(double? celsius) => celsius switch
    {
        null => HealthLevel.Unknown,
        double v when !double.IsFinite(v) || v < -40 || v > 150 => HealthLevel.Unknown,
        < 60 => HealthLevel.Good,
        < 70 => HealthLevel.Watch,
        < 80 => HealthLevel.Warning,
        _ => HealthLevel.Critical
    };
}

public sealed record StorageHealthInput(
    bool? DevicePassed, int? ExitStatus, double? TemperatureC, double? PowerOnHours,
    double? NvmeWearPercent, double? NvmeSparePercent, double? NvmeMediaErrors, int? NvmeCriticalWarning,
    double? ReallocatedSectors, double? PendingSectors, double? UncorrectableSectors,
    double? MaxLatencyMs = null);

public static class StorageHealthRules
{
    public static IReadOnlyList<HealthFinding> Assess(string component, StorageHealthInput i)
    {
        var f = new List<HealthFinding>();
        if (i.DevicePassed == false || (i.ExitStatus is int e && (e & 8) != 0))
            f.Add(new(component, HealthLevel.Critical, "SmartFailed", "Dispositivo reporta SMART reprovado."));
        if (i.NvmeCriticalWarning is int cw && cw != 0)
            f.Add(new(component, HealthLevel.Critical, "NvmeCriticalWarning", $"critical_warning=0x{cw:X2}"));
        if (i.NvmeMediaErrors is double me && me > 0)
            f.Add(new(component, HealthLevel.Critical, "NvmeMediaErrors", $"media_errors={me:0}"));
        if (i.NvmeSparePercent is double sp && sp < 10)
            f.Add(new(component, HealthLevel.Warning, "NvmeLowSpare", $"available_spare={sp:0}%"));
        if (i.NvmeWearPercent is double w)
        {
            if (w >= 100) f.Add(new(component, HealthLevel.Critical, "WearExhausted", $"wear={w:0}%"));
            else if (w >= 80) f.Add(new(component, HealthLevel.Warning, "WearHigh", $"wear={w:0}%"));
            else if (w >= 50) f.Add(new(component, HealthLevel.Watch, "WearModerate", $"wear={w:0}%"));
        }
        if (i.PendingSectors is double ps && ps > 0)
            f.Add(new(component, HealthLevel.Critical, "PendingSectors", $"pending={ps:0}"));
        if (i.UncorrectableSectors is double us && us > 0)
            f.Add(new(component, HealthLevel.Critical, "UncorrectableSectors", $"uncorrectable={us:0}"));
        if (i.ReallocatedSectors is double rs && rs > 0)
            f.Add(new(component, rs >= 10 ? HealthLevel.Warning : HealthLevel.Watch, "ReallocatedSectors", $"reallocated={rs:0}"));
        var t = ThermalRules.ClassifyStorage(i.TemperatureC);
        if (t is HealthLevel.Watch or HealthLevel.Warning or HealthLevel.Critical)
            f.Add(new(component, t, "StorageTemperature", $"temp={i.TemperatureC:0.#}C"));
        if (i.MaxLatencyMs is double lat && double.IsFinite(lat) && lat >= 1000)
            f.Add(new(component, HealthLevel.Watch, "LatencySpike",
                $"latencia maxima {lat:0} ms (maximo observado pelo driver; investigar espaco livre, cabo e firmware)"));
        if (f.Count == 0)
        {
            bool anyData = i.DevicePassed.HasValue || i.NvmeWearPercent.HasValue || i.ReallocatedSectors.HasValue ||
                           i.PendingSectors.HasValue || i.NvmeMediaErrors.HasValue;
            f.Add(anyData
                ? new(component, HealthLevel.Good, "NoIssueObserved", "Nenhum alerta nos atributos lidos; nao certifica vida util.")
                : new(component, HealthLevel.Unknown, "NoData", "Sem atributos SMART legiveis."));
        }
        return f;
    }
}

public static class BatteryRules
{
    /// <summary>Capacity retained = full-charge / design capacity.</summary>
    public static HealthFinding Assess(double? designMWh, double? fullChargeMWh, int? cycleCount)
    {
        if (designMWh is not double d || fullChargeMWh is not double fc || !(d > 0) || !(fc > 0) || fc > d * 1.5)
            return new("Battery", HealthLevel.Unknown, "NoData", "Capacidade de projeto/atual indisponivel ou inconsistente.");
        double pct = fc / d * 100;
        var level = pct >= 80 ? HealthLevel.Good : pct >= 60 ? HealthLevel.Watch : pct >= 40 ? HealthLevel.Warning : HealthLevel.Critical;
        return new("Battery", level, "CapacityRetained", $"{pct:0.#}% da capacidade de projeto" + (cycleCount is int c ? $"; ciclos={c}" : ""));
    }
}
