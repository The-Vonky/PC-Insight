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
// Synthetic results only: no clock, process, allocation pressure or hardware workload.
BenchmarkRun Run(int index, double? value) => new("cpu.scalar.single", "scalar.v1", "lane-steps/s", index, "Completed", value);
BenchmarkSummary Summ(params BenchmarkRun?[] runs) => BenchmarkRules.Summarize("cpu.scalar.single", "scalar.v1", runs);
var b = Summ(Run(3, 110), Run(1, 90), Run(2, 100));
Check("bench valid", b.Status, "StructurallyValid");
Check<double?>("bench minimum", b.Minimum, 90);
Check<double?>("bench median", b.Median, 100);
Check<double?>("bench maximum", b.Maximum, 110);
Check<double?>("bench spread", b.SpreadPercent, 20);
Check("bench absent", Summ().Reason, "NotRun");
Check("bench count", Summ(Run(1, 1)).Reason, "IncompleteOrUnexpectedRunCount");
Check("bench duplicate", Summ(Run(1, 1), Run(1, 2), Run(3, 3)).Reason, "InvalidOrIncompleteEvidence");
Check("bench method mismatch", Summ(Run(1, 1), Run(2, 2) with { MethodId = "other" }, Run(3, 3)).Reason, "InvalidOrIncompleteEvidence");
Check("bench unit mismatch", Summ(Run(1, 1), Run(2, 2) with { Unit = "ns" }, Run(3, 3)).Reason, "InvalidOrIncompleteEvidence");
Check("bench incomplete", Summ(Run(1, 1), Run(2, 2) with { Status = "Cancelled" }, Run(3, 3)).Reason, "InvalidOrIncompleteEvidence");
Check("bench nonfinite", Summ(Run(1, 1), Run(2, double.NaN), Run(3, 3)).Reason, "InvalidOrIncompleteEvidence");
Check("bench overflow", Summ(Run(1, double.Epsilon), Run(2, double.Epsilon), Run(3, double.MaxValue)).Reason, "InvalidSpread");
Check("bench invalid contract", BenchmarkRules.Summarize("unknown", "scalar.v1", []).Reason, "InvalidContract");
Check<double?>("bench no fabricated score", b.PerformanceScore, null);
Check("bench blocked", b.StressAuthorization, "BLOCKED");
Check("bench null method", BenchmarkRules.Summarize("cpu.scalar.single", null, []).Reason, "InvalidContract");
Check("bench null metric", BenchmarkRules.Summarize(null, "scalar.v1", []).Reason, "InvalidContract");
Console.WriteLine($"{checks} core assertions passed; stress remains BLOCKED.");
