using System.Globalization;
using System.Text.Json;
using PCInsight.Core;

int checks = 0;
void Check<T>(string name, T actual, T expected)
{
    if (!EqualityComparer<T>.Default.Equals(actual, expected))
        throw new InvalidOperationException($"{name}: expected {expected}; actual {actual}");
    checks++;
}

var cases = new (string Json, SpacePriority Expected)[]
{
    ("1.9", SpacePriority.High), ("0", SpacePriority.High), ("4.99", SpacePriority.High),
    ("5", SpacePriority.Investigate), ("9.99", SpacePriority.Investigate),
    ("10", SpacePriority.NoAlert), ("100", SpacePriority.NoAlert),
    ("100.1", SpacePriority.Indeterminate), ("-1", SpacePriority.Indeterminate),
    ("null", SpacePriority.Indeterminate), ("\"1.9\"", SpacePriority.Indeterminate),
    ("true", SpacePriority.Indeterminate)
};
var original = CultureInfo.CurrentCulture;
try
{
    foreach (var culture in new[] { "pt-BR", "en-US" })
    {
        CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo(culture);
        foreach (var (json, expected) in cases)
        {
            using var doc = JsonDocument.Parse(json);
            Check($"{culture}/{json}", SpaceRules.Assess(doc.RootElement), expected);
        }
    }
}
finally { CultureInfo.CurrentCulture = original; }

var cpu = new SampleSummary("Reported", "percent", 5, 5, 2, 13.6);
var memory = new SampleSummary("Reported", "MiB", 5, 5, 5958, 5966.4);
FindingPriority[] findings = [FindingPriority.High];
var a = AssessmentRules.Assess(UsageProfile.Contabilidade, 16, findings, cpu, memory);
Check("capacity", a.MemoryCapacityState, CapacityState.MeetsHeuristicReference);
Check("priority", a.ExistingFindingPriority, FindingPriority.High);
Check("cpu", a.CpuPassiveSignal, PassiveSignal.ThresholdNotObserved);
Check("ram", a.MemoryPassiveSignal, PassiveSignal.ThresholdNotObserved);
Check("adequacy", a.AdequacyStatus, "Indeterminate");
Check<double?>("score absent", a.PerformanceScore, null);
Check<string?>("upgrade absent", a.UpgradeRecommendation, null);
Check("other profile", AssessmentRules.Assess(UsageProfile.Edicao, 16, findings, cpu, memory).MemoryCapacityState, CapacityState.BelowHeuristicReference);
Check("partial", AssessmentRules.Assess(UsageProfile.Contabilidade, 16, findings, cpu with { Status = "Partial", Reported = 4 }, memory).CpuPassiveSignal, PassiveSignal.Unknown);
Check("missing capacity", AssessmentRules.Assess(UsageProfile.Contabilidade, null, findings, cpu, memory).MemoryCapacityState, CapacityState.Unknown);
Check("plan missing", AssessmentRules.PlanMemory(null).Status, "Unavailable");
Check("plan low", AssessmentRules.PlanMemory(2000).Status, "Unavailable");
Check<double?>("budget", AssessmentRules.PlanMemory(5958).BudgetMiB, 128);
Check<double?>("working set", AssessmentRules.PlanMemory(5958).WorkingSetMiB, 64);
Check("plan blocked", AssessmentRules.PlanMemory(5958).StressAuthorization, "BLOCKED");
Check("priority empty", AssessmentRules.Assess(UsageProfile.Contabilidade, 16, [], cpu, memory).ExistingFindingPriority, FindingPriority.Indeterminate);
Check("priority urgent", AssessmentRules.Assess(UsageProfile.Contabilidade, 16, [FindingPriority.High, FindingPriority.Urgent], cpu, memory).ExistingFindingPriority, FindingPriority.Urgent);
Check("CPU threshold", AssessmentRules.Assess(UsageProfile.Contabilidade, 16, [], cpu with { Mean = 85 }, memory).CpuPassiveSignal, PassiveSignal.ThresholdObserved);
Check("RAM threshold", AssessmentRules.Assess(UsageProfile.Contabilidade, 16, [], cpu, memory with { Minimum = 1023 }).MemoryPassiveSignal, PassiveSignal.ThresholdObserved);
Check("nonfinite memory", AssessmentRules.PlanMemory(double.NaN).Status, "Unavailable");
Console.WriteLine($"{checks} core assertions passed; stress remains BLOCKED.");
