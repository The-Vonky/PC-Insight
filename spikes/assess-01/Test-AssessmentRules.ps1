$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assessment-Rules.ps1')
function Assert-Equal($Name,$Actual,$Expected){if($Actual -ne $Expected){throw "Failed: $Name / $Actual / $Expected"}}
$r=[pscustomobject]@{MemoryModulesGiB=16;Findings=@([pscustomobject]@{Priority='Alta'});Telemetry=[pscustomobject]@{Summary=[pscustomobject]@{CpuUsage=[pscustomobject]@{Status='Reported';Unit='percent';Total=5;Reported=5;Mean=13.6};AvailableMemory=[pscustomobject]@{Status='Reported';Unit='MiB';Total=5;Reported=5;Minimum=5958}}}}
$a=Get-PcInsightProfileAssessment $r Contabilidade
Assert-Equal 'capacity' $a.MemoryCapacityState MeetsHeuristicReference
Assert-Equal 'priority' $a.ExistingFindingPriority Alta
Assert-Equal 'cpu' $a.CpuPassiveSignal HighMeanNotObserved
Assert-Equal 'ram' $a.MemoryPassiveSignal LowAvailableMemoryNotObserved
Assert-Equal 'adequacy' $a.AdequacyStatus Indeterminate
Assert-Equal 'score absent' $a.PerformanceScore $null
Assert-Equal 'upgrade absent' $a.UpgradeRecommendation $null
Assert-Equal 'other profile' (Get-PcInsightProfileAssessment $r Edicao).MemoryCapacityState BelowHeuristicReference
$r.Telemetry.Summary.CpuUsage.Status='Partial'
Assert-Equal 'partial data' (Get-PcInsightProfileAssessment $r Contabilidade).CpuPassiveSignal Unknown
$r.MemoryModulesGiB=$null
Assert-Equal 'missing capacity' (Get-PcInsightProfileAssessment $r Contabilidade).MemoryCapacityState Unknown
Assert-Equal 'plan missing' (Get-PcInsightMemoryTestPlan $null).Status Unavailable
Assert-Equal 'plan low memory' (Get-PcInsightMemoryTestPlan 2000).Status Unavailable
Assert-Equal 'plan capped' (Get-PcInsightMemoryTestPlan 5958).BudgetMiB 128
Assert-Equal 'working set' (Get-PcInsightMemoryTestPlan 5958).WorkingSetMiB 64
Assert-Equal 'plan blocked' (Get-PcInsightMemoryTestPlan 5958).StressAuthorization BLOCKED
Write-Host '15 profile and memory planning assertions passed; stress remains BLOCKED.'
