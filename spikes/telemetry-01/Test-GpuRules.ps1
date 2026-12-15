$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Gpu-Rules.ps1')
function New-GpuFixture($Process,$Engine,$Value) {
    [pscustomobject]@{Name="pid_$($Process)_luid_0x0_0x1_phys_0_eng_$($Engine)_engtype_3D";UtilizationPercentage=$Value}
}
function Assert-Gpu($Name,$Rows,$Status,$Value) {
    $r=Get-PcInsightGpuEngineSummary -Rows $Rows
    if ($r.Status -ne $Status -or $r.Value -ne $Value) { throw "Failed: $Name" }
    if (($r | ConvertTo-Json -Compress) -match 'pid_|luid_') { throw 'Identity leaked' }
}
Assert-Gpu 'empty' @() 'Unavailable' $null
Assert-Gpu 'zero' @((New-GpuFixture 1 0 0)) 'Reported' 0
Assert-Gpu 'same engine' @((New-GpuFixture 1 0 20),(New-GpuFixture 2 0 30)) 'Reported' 50
Assert-Gpu 'different engines' @((New-GpuFixture 1 0 30),(New-GpuFixture 1 1 40)) 'Reported' 40
Assert-Gpu 'over 100' @((New-GpuFixture 1 0 60),(New-GpuFixture 2 0 50)) 'Unavailable' $null
Assert-Gpu 'duplicate' @((New-GpuFixture 1 0 20),(New-GpuFixture 1 0 20)) 'Unavailable' $null
Assert-Gpu 'invalid value' @((New-GpuFixture 1 0 20),(New-GpuFixture 2 0 '30')) 'Unavailable' $null
Assert-Gpu 'unknown name' @([pscustomobject]@{Name='unknown';UtilizationPercentage=10}) 'Unavailable' $null
Write-Host '8 GPU aggregation cases passed.'
