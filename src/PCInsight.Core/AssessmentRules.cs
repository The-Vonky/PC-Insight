namespace PCInsight.Core;

public enum UsageProfile { Administrativo, Contabilidade, Desenvolvimento, Gaming, Edicao, IA }
public enum CapacityState { Unknown, BelowHeuristicReference, MeetsHeuristicReference }
public enum PassiveSignal { Unknown, ThresholdObserved, ThresholdNotObserved }
public enum FindingPriority { Indeterminate, Investigate, High, Urgent }

public sealed record SampleSummary(string Status, string Unit, int Total, int Reported,
    double? Minimum, double? Mean);

public sealed record ProfileAssessment(UsageProfile Profile, int MemoryReferenceGiB,
    double? InstalledModuleGiB, CapacityState MemoryCapacityState,
    FindingPriority ExistingFindingPriority, PassiveSignal CpuPassiveSignal,
    PassiveSignal MemoryPassiveSignal)
{
    public string AdequacyStatus => "Indeterminate";
    public double? PerformanceScore => null;
    public string? UpgradeRecommendation => null;
    public string StressAuthorization => "BLOCKED";
}

public sealed record MemoryTestPlan(double? BudgetMiB, double? WorkingSetMiB, string? Reason)
{
    public string Status => BudgetMiB.HasValue ? "ProposedOnly" : "Unavailable";
    public int Threads => 1;
    public string StressAuthorization => "BLOCKED";
}

public static class AssessmentRules
{
    private static bool InRange(double? value, double min, double max) =>
        value is double n && double.IsFinite(n) && n >= min && n <= max;

    public static int Reference(UsageProfile profile) => profile switch
    {
        UsageProfile.Administrativo => 8,
        UsageProfile.Contabilidade or UsageProfile.Desenvolvimento or UsageProfile.Gaming => 16,
        UsageProfile.Edicao or UsageProfile.IA => 32,
        _ => throw new ArgumentOutOfRangeException(nameof(profile))
    };

    private static bool Complete(SampleSummary? summary, string unit) =>
        summary is { Status: "Reported", Total: 5, Reported: 5 } &&
        string.Equals(summary.Unit, unit, StringComparison.OrdinalIgnoreCase);

    public static ProfileAssessment Assess(UsageProfile profile, double? installedGiB,
        IEnumerable<FindingPriority> priorities, SampleSummary? cpu, SampleSummary? memory)
    {
        int reference = Reference(profile);
        var capacity = InRange(installedGiB, .125, 1048576)
            ? installedGiB!.Value < reference ? CapacityState.BelowHeuristicReference : CapacityState.MeetsHeuristicReference
            : CapacityState.Unknown;
        var highest = FindingPriority.Indeterminate;
        foreach (var priority in priorities)
            if (Enum.IsDefined(priority) && (int)priority > (int)highest) highest = priority;

        var cpuSignal = Complete(cpu, "percent") && InRange(cpu?.Mean, 0, 100)
            ? cpu!.Mean!.Value >= 85 ? PassiveSignal.ThresholdObserved : PassiveSignal.ThresholdNotObserved
            : PassiveSignal.Unknown;
        var memorySignal = Complete(memory, "MiB") && InRange(memory?.Minimum, 0, 1073741824)
            ? memory!.Minimum!.Value < 1024 ? PassiveSignal.ThresholdObserved : PassiveSignal.ThresholdNotObserved
            : PassiveSignal.Unknown;
        return new(profile, reference, capacity == CapacityState.Unknown ? null : installedGiB,
            capacity, highest, cpuSignal, memorySignal);
    }

    public static MemoryTestPlan PlanMemory(double? availableMiB)
    {
        if (!InRange(availableMiB, 0, 1073741824)) return new(null, null, "InvalidAvailableMemory");
        double available = availableMiB!.Value;
        if (available < 2176) return new(null, null, "InsufficientHeadroom");
        double budget = Math.Floor(Math.Min(128, Math.Min(available / 16, available - 2048)));
        return budget < 16 ? new(null, null, "InsufficientHeadroom")
            : new(budget, Math.Floor(budget / 2), null);
    }
}
