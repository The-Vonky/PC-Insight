$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Thermal-Rules.ps1')
$now=[datetimeoffset]::Parse('2026-12-15T18:00:00Z')
function New-Fixture($Component='CpuPackage',$Temperature=50,$Age=1,$Mapped=$true,$Approved=$true,$Status='Reported',$Limit=80) {
    [pscustomobject]@{Component=$Component;TemperatureC=$Temperature;SampledAtUtc=$now.AddSeconds(-$Age).ToString('o');MappingVerified=$Mapped;ProviderApproved=$Approved;Status=$Status;StopLimitC=$Limit}
}
function Assert-Decision($Name,$Rows,$Components,$Expected) {
    $r=Get-PcInsightThermalDecision -Readings $Rows -RequiredComponents $Components -NowUtc $now
    if ($r.Decision -ne $Expected -or $r.StressAuthorization -ne 'BLOCKED') { throw "Failed: $Name" }
}
Assert-Decision 'valid fixture' @((New-Fixture)) @('CpuPackage') PolicySatisfied
Assert-Decision 'missing CPU' @() @('CpuPackage') Blocked
Assert-Decision 'empty policy' @() @() Blocked
Assert-Decision 'unmapped' @((New-Fixture -Mapped $false)) @('CpuPackage') Blocked
Assert-Decision 'unapproved' @((New-Fixture -Approved $false)) @('CpuPackage') Blocked
Assert-Decision 'stale' @((New-Fixture -Age 4)) @('CpuPackage') Blocked
Assert-Decision 'future' @((New-Fixture -Age -1)) @('CpuPackage') Blocked
Assert-Decision 'threshold equality' @((New-Fixture -Temperature 80)) @('CpuPackage') Blocked
Assert-Decision 'over limit' @((New-Fixture -Temperature 81)) @('CpuPackage') Blocked
Assert-Decision 'nonfinite' @((New-Fixture -Temperature ([double]::NaN))) @('CpuPackage') Blocked
Assert-Decision 'numeric string' @((New-Fixture -Temperature '50')) @('CpuPackage') Blocked
Assert-Decision 'duplicate' @((New-Fixture),(New-Fixture)) @('CpuPackage') Blocked
Assert-Decision 'missing GPU' @((New-Fixture)) @('CpuPackage','GpuCore') Blocked
Assert-Decision 'both valid' @((New-Fixture),(New-Fixture -Component GpuCore)) @('CpuPackage','GpuCore') PolicySatisfied
Assert-Decision 'invalid limit' @((New-Fixture -Limit 120)) @('CpuPackage') Blocked
Assert-Decision 'unavailable status' @((New-Fixture -Status Unavailable)) @('CpuPackage') Blocked
Write-Host '16 thermal policy cases passed; stress remains BLOCKED.'
