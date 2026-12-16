using System.Text.RegularExpressions;

namespace PCInsight.Core;

public sealed record BenchmarkRun(string MetricId, string MethodId, string Unit,
    int RunIndex, string Status, double? Value);

public sealed record BenchmarkSummary(string? MetricId, string? MethodId, string? Unit,
    string Status, string? Reason, int ReportedRuns,
    double? Minimum = null, double? Median = null, double? Maximum = null,
    double? SpreadPercent = null)
{
    public int ExpectedRuns => 3;
    public string EvidenceTrust => "NotVerified";
    public double? PerformanceScore => null;
    public string StressAuthorization => "BLOCKED";
}

public static class BenchmarkRules
{
    public static string? UnitFor(string? metric) => metric switch
    {
        "cpu.scalar.single" => "lane-steps/s",
        "ram.latency" => "ns",
        "ram.read" or "ram.write" or "ram.copy" => "bytes/s",
        _ => null
    };

    public static BenchmarkSummary Summarize(string? metric, string? method,
        IReadOnlyList<BenchmarkRun?>? runs)
    {
        var unit = UnitFor(metric);
        BenchmarkSummary Reject(string reason, int count = 0) =>
            new(metric, method, unit, "Unavailable", reason, count);
        if (unit is null || method is null || method.Length is < 1 or > 96 ||
            !Regex.IsMatch(method, @"\A[a-z0-9][a-z0-9._-]*\z", RegexOptions.CultureInvariant))
            return Reject("InvalidContract");
        if (runs is null || runs.Count == 0) return Reject("NotRun");
        if (runs.Count != 3) return Reject("IncompleteOrUnexpectedRunCount");

        var seen = new HashSet<int>();
        var values = new List<double>(3);
        foreach (var run in runs)
        {
            if (run is null || run.MetricId != metric || run.MethodId != method ||
                run.Unit != unit || run.Status != "Completed" ||
                run.RunIndex is < 1 or > 3 ||
                run.Value is not double value || !double.IsFinite(value) ||
                value <= 0 || !seen.Add(run.RunIndex))
                continue;
            values.Add(value);
        }
        if (values.Count != 3) return Reject("InvalidOrIncompleteEvidence", values.Count);
        values.Sort();
        var spread = (values[2] - values[0]) / values[1] * 100;
        if (!double.IsFinite(spread)) return Reject("InvalidSpread", 3);
        return new(metric, method, unit, "StructurallyValid", null, 3,
            values[0], values[1], values[2], Math.Round(spread, 4));
    }
}
