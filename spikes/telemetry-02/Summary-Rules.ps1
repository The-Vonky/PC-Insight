# Pure summary of sampled metrics. A missing observation is never zero.
function Get-PcInsightSampleSummary {
    param([object[]]$Observations,[string]$Unit)
    $values=@(foreach ($o in $Observations) {
        if ($null -eq $o -or $o.Status -ne 'Reported' -or $o.Unit -ne $Unit) { continue }
        $v=$o.Value
        if ($null -eq $v -or $v -is [string] -or $v -is [bool]) { continue }
        try { $n=[double]$v } catch { continue }
        if ([double]::IsNaN($n) -or [double]::IsInfinity($n) -or $n -lt 0) { continue }
        if ($Unit -eq 'percent' -and $n -gt 100) { continue }
        $n
    })
    $total=$Observations.Count
    $count=$values.Count
    $state='Unavailable'
    $min=$null; $max=$null; $avg=$null
    if ($count -gt 0) {
        $state=if ($count -eq $total) {'Reported'}else{'Partial'}
        $stats=$values | Measure-Object -Minimum -Maximum -Average
        $min=$stats.Minimum; $max=$stats.Maximum; $avg=[math]::Round($stats.Average,2)
    }
    [pscustomobject]@{Status=$state;Unit=$Unit;Reported=$count;Total=$total;Minimum=$min;Maximum=$max;Mean=$avg}
}
