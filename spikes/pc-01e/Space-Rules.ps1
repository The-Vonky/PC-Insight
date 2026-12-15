# JSON numbers must remain numbers; no locale-dependent roundtrip via string.
function Get-PcInsightFreePercent {
    param([object]$Value)
    if ($null -eq $Value) { return $null }
    if ($Value -isnot [byte] -and $Value -isnot [sbyte] -and $Value -isnot [int16] -and $Value -isnot [uint16] -and $Value -isnot [int32] -and $Value -isnot [uint32] -and $Value -isnot [int64] -and $Value -isnot [uint64] -and $Value -isnot [single] -and $Value -isnot [double] -and $Value -isnot [decimal]) { return $null }
    $pct=[double]$Value
    if ([double]::IsNaN($pct) -or [double]::IsInfinity($pct) -or $pct -lt 0 -or $pct -gt 100) { return $null }
    return $pct
}
function Get-PcInsightSpacePriority {
    param([object]$Value)
    $pct=Get-PcInsightFreePercent $Value
    if ($null -eq $pct) { return 'Indeterminado' }
    if ($pct -lt 5) { return 'Alta' }
    if ($pct -lt 10) { return 'Investigar' }
    return 'Sem alerta'
}
