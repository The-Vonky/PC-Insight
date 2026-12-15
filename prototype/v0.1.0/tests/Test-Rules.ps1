$ErrorActionPreference='Stop'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'Rules.ps1')
function Assert-True($condition, $message) { if (-not $condition) { throw $message } }
function New-Fixture($ram,$health) {
    [pscustomobject]@{MemoryGiB=$ram;PhysicalDisks=[pscustomobject]@{Status='OK';Data=@([pscustomobject]@{DeviceId=0;HealthStatus=$health;Reliability=[pscustomobject]@{Status='OK';Data=[pscustomobject]@{ReadErrorsUncorrected=0;WriteErrorsUncorrected=0}}})};Volumes=[pscustomobject]@{Status='OK';Data=@()};Whea=[pscustomobject]@{Status='OK';Data=[pscustomobject]@{Count=0}}}
}
$a=@(Get-PcInsightFindings (New-Fixture 8 'Healthy') 'Contabilidade')
Assert-True (@($a | Where-Object Component -eq 'RAM').Count -eq 1) 'RAM investigation expected'
$b=@(Get-PcInsightFindings (New-Fixture 8 'Healthy') 'Administrativo')
Assert-True (@($b | Where-Object Component -eq 'RAM').Count -eq 0) 'No RAM flag for administrative profile at reference'
$c=@(Get-PcInsightFindings (New-Fixture 16 'Unhealthy') 'Contabilidade')
Assert-True (@($c | Where-Object Priority -eq 'Urgente').Count -eq 1) 'Urgent disk flag expected'
$d=@(Get-PcInsightFindings (New-Fixture $null 'Unknown') 'Contabilidade')
Assert-True (@($d | Where-Object Priority -eq 'Indeterminado').Count -eq 2) 'Missing data must remain unknown'
Write-Host '4 rule tests passed.'
