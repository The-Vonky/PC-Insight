$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Result-Rules.ps1')
function New-Run($Index,$Value,$Status='Completed',$Unit='lane-steps/s',$Method='scalar-fixture-v1'){
    [pscustomobject]@{MetricId='cpu.scalar.single';MethodId=$Method;RunIndex=$Index;Value=$Value;Status=$Status;Unit=$Unit}
}
function Assert-Result($Name,$Rows,$Expected,$Median=$null){
    $r=Get-PcInsightBenchmarkSummary -MetricId 'cpu.scalar.single' -MethodId 'scalar-fixture-v1' -Runs $Rows
    if($r.Status -ne $Expected -or $r.Median -ne $Median -or $null -ne $r.PerformanceScore -or $r.StressAuthorization -ne 'BLOCKED'){throw "Failed: $Name"}
}
Assert-Result 'valid' @((New-Run 1 100),(New-Run 2 120),(New-Run 3 110)) StructurallyValid 110
Assert-Result 'not run' @() Unavailable
Assert-Result 'missing' @((New-Run 1 100),(New-Run 2 120)) Unavailable
Assert-Result 'duplicate' @((New-Run 1 100),(New-Run 1 120),(New-Run 3 110)) Unavailable
Assert-Result 'cancelled' @((New-Run 1 100),(New-Run 2 120 Cancelled),(New-Run 3 110)) Unavailable
Assert-Result 'zero' @((New-Run 1 100),(New-Run 2 0),(New-Run 3 110)) Unavailable
Assert-Result 'negative' @((New-Run 1 100),(New-Run 2 -5),(New-Run 3 110)) Unavailable
Assert-Result 'nan' @((New-Run 1 100),(New-Run 2 ([double]::NaN)),(New-Run 3 110)) Unavailable
Assert-Result 'numeric string' @((New-Run 1 100),(New-Run 2 '120'),(New-Run 3 110)) Unavailable
Assert-Result 'wrong unit' @((New-Run 1 100),(New-Run 2 120 Completed ns),(New-Run 3 110)) Unavailable
Assert-Result 'different method' @((New-Run 1 100),(New-Run 2 120 Completed 'lane-steps/s' 'scalar-fixture-v2'),(New-Run 3 110)) Unavailable
Assert-Result 'extra' @((New-Run 1 100),(New-Run 2 120),(New-Run 3 110),(New-Run 4 115)) Unavailable
Write-Host '12 benchmark result contract cases passed; stress remains BLOCKED.'
