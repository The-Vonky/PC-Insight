namespace PCInsight.Core;

public enum MeasurementState { Measured, Unavailable, Failed, Cancelled }

/// <summary>Single measurement. A missing value is never zero: Value is null unless State is Measured.</summary>
public sealed record Measurement(string Id, string Unit, double? Value, MeasurementState State, string? Note = null)
{
    public static Measurement Ok(string id, string unit, double value) =>
        double.IsFinite(value) && value >= 0
            ? new(id, unit, value, MeasurementState.Measured)
            : new(id, unit, null, MeasurementState.Failed, "NonFiniteOrNegative");
    public static Measurement Unavailable(string id, string unit, string reason) => new(id, unit, null, MeasurementState.Unavailable, reason);
    public static Measurement Failed(string id, string unit, string reason) => new(id, unit, null, MeasurementState.Failed, reason);
    public static Measurement Cancelled(string id, string unit, string reason) => new(id, unit, null, MeasurementState.Cancelled, reason);
}

public enum RunOutcome { Completed, Cancelled, AbortedBySafety, Refused, Failed }

/// <summary>Result of a load run. Errors = verified computation/memory/data mismatches (never inferred).</summary>
public sealed record EngineResult(string Engine, RunOutcome Outcome, AbortReason AbortReason,
    TimeSpan Elapsed, long VerificationErrors, IReadOnlyList<Measurement> Measurements, string? Detail = null)
{
    public string EvidenceTrust => "NotVerified";
    /// <summary>Only a Completed run with zero errors is "no error observed"; never a health certificate.</summary>
    public bool NoErrorObserved => Outcome == RunOutcome.Completed && VerificationErrors == 0;
}
