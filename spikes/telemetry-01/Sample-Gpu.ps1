[CmdletBinding()]
param([ValidateRange(2,10)][int]$Samples=3,[ValidateRange(1,5)][int]$IntervalSec=2)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
. (Join-Path $PSScriptRoot 'Gpu-Rules.ps1')
$results=@(for($i=0;$i -lt $Samples;$i++) {
    $t=[DateTime]::UtcNow.ToString('o')
    try {
        $rows=@(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -OperationTimeoutSec 5 -ErrorAction Stop | Select-Object Name,UtilizationPercentage)
        $metric=Get-PcInsightGpuEngineSummary -Rows $rows
    } catch {
        $metric=Get-PcInsightGpuEngineSummary -Rows @()
        $metric.Reason='CounterQueryFailed'
    }
    [pscustomobject]@{Index=$i+1;StartedAtUtc=$t;FinishedAtUtc=[DateTime]::UtcNow.ToString('o');GpuBusiestEngine=$metric}
    if($i -lt ($Samples-1)){Start-Sleep -Seconds $IntervalSec}
})
[pscustomobject]@{SchemaVersion='0.1.0';Mode='Passive';Samples=$results;ThermalStatus='NotCollected';Limit='Experimental maximum across observed engines; not calibrated against Task Manager. No adapter mapping, no guaranteed global timeout, no workload.'}
