$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Summary-Rules.ps1')
function New-Observation($Status,$Value,$Unit='percent') { [pscustomobject]@{Status=$Status;Value=$Value;Unit=$Unit} }
function Assert-Summary($Name,$Rows,$Status,$Count,$Min,$Max,$Mean) {
    $r=Get-PcInsightSampleSummary -Observations $Rows -Unit 'percent'
    if ($r.Status -ne $Status -or $r.Reported -ne $Count -or $r.Total -ne $Rows.Count -or $r.Minimum -ne $Min -or $r.Maximum -ne $Max -or $r.Mean -ne $Mean) { throw "Failed: $Name" }
}
Assert-Summary 'zero' @((New-Observation Reported 0)) Reported 1 0 0 0
Assert-Summary 'missing' @((New-Observation Unavailable $null)) Unavailable 0 $null $null $null
Assert-Summary 'partial' @((New-Observation Unavailable $null),(New-Observation Reported 8),(New-Observation Reported 4)) Partial 2 4 8 6
Assert-Summary 'range' @((New-Observation Reported 101),(New-Observation Reported -1)) Unavailable 0 $null $null $null
Assert-Summary 'unit' @((New-Observation Reported 12 'MHz')) Unavailable 0 $null $null $null
Assert-Summary 'numeric string' @((New-Observation Reported '0')) Unavailable 0 $null $null $null
Assert-Summary 'nonfinite' @((New-Observation Reported ([double]::NaN))) Unavailable 0 $null $null $null
Assert-Summary 'empty' @() Unavailable 0 $null $null $null
Write-Host '8 telemetry summary cases passed.'
