# Offline assessment of an existing combined report. Does not modify files or query hardware.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ReportPath,[ValidateSet('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA')][string]$Profile)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assessment-Rules.ps1')
$file=Get-Item -LiteralPath $ReportPath
if($file.PSIsContainer -or $file.Length -le 0 -or $file.Length -gt 20MB){throw 'Invalid report file.'}
$r=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
if($r.SchemaVersion -ne '0.1.0-experimental-combined' -or $null -eq $r.Inventory){throw 'Unsupported combined report.'}
if([string]::IsNullOrWhiteSpace($Profile)){$Profile=$r.Inventory.Profile}
$a=Get-PcInsightProfileAssessment -Combined $r -Profile $Profile
[pscustomobject]@{
    Mode='OfflineHistoricalAssessment';InventoryCollectedAt=$r.InventoryCollectedAt;TelemetryStartedAtUtc=$r.Telemetry.StartedAtUtc
    Assessment=$a
    MemoryBenchmarkPlan=Get-PcInsightMemoryTestPlan -AvailableMiB $(if($a.MemoryPassiveSignal -ne 'Unknown'){$r.Telemetry.Summary.AvailableMemory.Minimum}else{$null})
    StressAuthorization='BLOCKED'
    Limit='Historical data only; plan is not execution authorization. Fresh measurements and independent safety gates required.'
}
