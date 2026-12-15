# Pure aggregation: no hardware access; never emit process IDs or adapter LUIDs.
function Get-PcInsightGpuEngineSummary {
    param([object[]]$Rows)
    $groups=@{}
    $seen=@{}
    $rejected=0
    $duplicates=0
    $accepted=0
    foreach ($row in $Rows) {
        if ($null -eq $row -or $row.Name -isnot [string] -or $row.Name -notmatch '^pid_(\d+)_luid_(0x[0-9a-f]+_0x[0-9a-f]+)_phys_(\d+)_eng_(\d+)_engtype_([A-Za-z0-9_]+)$') {
            $rejected++; continue
        }
        $key="$($Matches[2])/$($Matches[3])/$($Matches[4])"
        $instance="$($Matches[1])/$key"
        $v=$row.UtilizationPercentage
        if ($null -eq $v -or $v -is [string] -or $v -is [bool]) { $rejected++; continue }
        try { $n=[double]$v } catch { $rejected++; continue }
        if ([double]::IsNaN($n) -or [double]::IsInfinity($n) -or $n -lt 0 -or $n -gt 100) { $rejected++; continue }
        if ($seen.ContainsKey($instance)) { $duplicates++; continue }
        $seen[$instance]=$true
        if (-not $groups.ContainsKey($key)) { $groups[$key]=0.0 }
        $groups[$key]+=$n
        $accepted++
    }
    $value=$null
    $state='Unavailable'
    $reason='NoValidInstances'
    if ($accepted -gt 0) {
        $peak=($groups.Values | Measure-Object -Maximum).Maximum
        if ($duplicates -gt 0 -or $peak -gt 100) { $reason='AmbiguousOrOutOfRangeAggregation' }
        elseif ($rejected -gt 0) { $reason='IncompleteInstances' }
        else { $value=[double]$peak; $state='Reported'; $reason=$null }
    }
    [pscustomobject]@{
        Status=$state; Value=$value; Unit='percent'
        Source='GPUPerformanceCounters_GPUEngine.UtilizationPercentage'
        Method='MaximumOfPerEngineProcessSums'
        AcceptedInstances=$accepted; RejectedInstances=$rejected
        DuplicateInstances=$duplicates; ObservedEngines=$groups.Count
        Reason=$reason
    }
}
