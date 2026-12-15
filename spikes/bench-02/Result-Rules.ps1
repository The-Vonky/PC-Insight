# Pure result contract spike. No workload launcher, reference database or hardware access.
function Test-PcInsightPositiveNumber($Value) {
    if ($null -eq $Value -or $Value -is [bool] -or $Value -is [string] -or $Value -is [array]) { return $false }
    if ($Value -isnot [ValueType]) { return $false }
    try { $n=[double]$Value } catch { return $false }
    return (-not [double]::IsNaN($n) -and -not [double]::IsInfinity($n) -and $n -gt 0)
}
function Get-PcInsightBenchmarkSummary {
    param([string]$MetricId,[string]$MethodId,[object[]]$Runs)
    # Versioned experimental contract; no measured reference or performance score yet.
    $units=@{'cpu.scalar.single'='lane-steps/s';'ram.latency'='ns';'ram.read'='bytes/s';'ram.write'='bytes/s';'ram.copy'='bytes/s'}
    $out=[ordered]@{
        SchemaVersion='0.1.0-experimental';MetricId=$MetricId;MethodId=$MethodId
        Status='Unavailable';Reason=$null;ExpectedRuns=3;ReportedRuns=0;Unit=$null
        Minimum=$null;Median=$null;Maximum=$null;SpreadPercent=$null
        PerformanceScore=$null;EvidenceTrust='NotVerified';StressAuthorization='BLOCKED'
    }
    if(-not $units.ContainsKey($MetricId) -or $MethodId -cnotmatch '^[a-z0-9][a-z0-9._-]{0,95}$'){
        $out.Reason='InvalidContract';return [pscustomobject]$out
    }
    $out.Unit=$units[$MetricId]
    if($Runs.Count -eq 0){$out.Reason='NotRun';return [pscustomobject]$out}
    if($Runs.Count -ne 3){$out.Reason='IncompleteOrUnexpectedRunCount';return [pscustomobject]$out}
    $seen=@{}
    $values=@(foreach($r in $Runs){
        if($null -eq $r -or $r.MetricId -cne $MetricId -or $r.MethodId -cne $MethodId -or $r.Unit -cne $out.Unit -or $r.Status -cne 'Completed'){continue}
        if(-not (Test-PcInsightPositiveNumber $r.RunIndex) -or $r.RunIndex -notin @(1,2,3) -or $seen.ContainsKey([int]$r.RunIndex)){continue}
        if(-not (Test-PcInsightPositiveNumber $r.Value)){continue}
        $seen[[int]$r.RunIndex]=$true
        [double]$r.Value
    })
    $out.ReportedRuns=$values.Count
    if($values.Count -ne 3){$out.Reason='InvalidOrIncompleteEvidence';return [pscustomobject]$out}
    $sorted=@($values | Sort-Object)
    $spread=100.0*(($sorted[2]-$sorted[0])/$sorted[1])
    if([double]::IsNaN($spread) -or [double]::IsInfinity($spread)){$out.Reason='InvalidSpread';return [pscustomobject]$out}
    $out.Status='StructurallyValid'
    $out.Minimum=$sorted[0];$out.Median=$sorted[1];$out.Maximum=$sorted[2];$out.SpreadPercent=[math]::Round($spread,4)
    [pscustomobject]$out
}
