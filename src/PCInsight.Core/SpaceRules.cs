using System.Text.Json;

namespace PCInsight.Core;

public enum SpacePriority { Indeterminate, High, Investigate, NoAlert }

public static class SpaceRules
{
    public static double? ReadFreePercent(JsonElement value)
    {
        if (value.ValueKind != JsonValueKind.Number ||
            !value.TryGetDouble(out double percent) ||
            !double.IsFinite(percent) || percent < 0 || percent > 100)
            return null;
        return percent;
    }

    public static SpacePriority Assess(JsonElement value)
    {
        var percent = ReadFreePercent(value);
        return percent switch
        {
            null => SpacePriority.Indeterminate,
            < 5 => SpacePriority.High,
            < 10 => SpacePriority.Investigate,
            _ => SpacePriority.NoAlert
        };
    }
}
