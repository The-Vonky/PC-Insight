# Pure experimental thermal policy; does not launch, authorize or stop any workload.
function Get-PcInsightThermalDecision {
    param(
        [object[]]$Readings,
        [string[]]$RequiredComponents,
        [datetimeoffset]$NowUtc,
        [double]$MaxAgeSeconds=3
    )
    $reasons=New-Object 'System.Collections.Generic.List[string]'
    if ($RequiredComponents.Count -eq 0) { $reasons.Add('NoRequiredComponents') }
    if ([double]::IsNaN($MaxAgeSeconds) -or [double]::IsInfinity($MaxAgeSeconds) -or $MaxAgeSeconds -le 0 -or $MaxAgeSeconds -gt 10) { $reasons.Add('InvalidFreshnessPolicy') }
    foreach ($component in ($RequiredComponents | Select-Object -Unique)) {
        if ($component -notin @('CpuPackage','GpuCore')) { $reasons.Add('UnknownRequiredComponent'); continue }
        $matchesForComponent=@($Readings | Where-Object { $_.Component -ceq $component })
        if ($matchesForComponent.Count -ne 1) { $reasons.Add(('{0}:MissingOrAmbiguous' -f $component)); continue }
        $r=$matchesForComponent[0]
        if ($r.Status -cne 'Reported' -or $r.MappingVerified -isnot [bool] -or -not $r.MappingVerified -or $r.ProviderApproved -isnot [bool] -or -not $r.ProviderApproved) {
            $reasons.Add(('{0}:Unverified' -f $component)); continue
        }
        $v=$r.TemperatureC
        $limit=$r.StopLimitC
        if ($null -eq $v -or $null -eq $limit -or $v -is [string] -or $limit -is [string] -or $v -is [bool] -or $limit -is [bool]) {
            $reasons.Add(('{0}:InvalidValue' -f $component)); continue
        }
        try { $v=[double]$v; $limit=[double]$limit } catch { $reasons.Add(('{0}:InvalidValue' -f $component)); continue }
        if ([double]::IsNaN($v) -or [double]::IsInfinity($v) -or [double]::IsNaN($limit) -or [double]::IsInfinity($limit) -or $v -lt -40 -or $v -gt 150 -or $limit -le 0 -or $limit -gt 100) {
            $reasons.Add(('{0}:InvalidValue' -f $component)); continue
        }
        $stamp=[datetimeoffset]::MinValue
        if ($r.SampledAtUtc -isnot [string] -or $r.SampledAtUtc -notmatch '(Z|\+00:00)$' -or -not [datetimeoffset]::TryParse($r.SampledAtUtc,[ref]$stamp)) {
            $reasons.Add(('{0}:InvalidTimestamp' -f $component)); continue
        }
        $age=($NowUtc-$stamp).TotalSeconds
        if ($age -lt 0 -or $age -gt $MaxAgeSeconds) { $reasons.Add(('{0}:StaleOrFuture' -f $component)); continue }
        if ($v -ge $limit) { $reasons.Add(('{0}:LimitReached' -f $component)) }
    }
    $state=if ($reasons.Count -eq 0) {'PolicySatisfied'}else{'Blocked'}
    [pscustomobject]@{Decision=$state;Reasons=@($reasons.ToArray());StressAuthorization='BLOCKED';Mode='PurePolicyOnly'}
}
