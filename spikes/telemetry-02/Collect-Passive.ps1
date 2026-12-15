# Combine existing passive samplers; sequential, not synchronized.
[CmdletBinding()]
param([switch]$IncludeAmdThermal)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Summary-Rules.ps1')
$started=[DateTime]::UtcNow.ToString('o')
$windows=$null; $gpu=$null
try { $windows=& (Join-Path $PSScriptRoot '..\telemetry-01\Sample-Windows.ps1') -Samples 5 -IntervalSec 2 } catch {}
try { $gpu=& (Join-Path $PSScriptRoot '..\telemetry-01\Sample-Gpu.ps1') -Samples 3 -IntervalSec 2 } catch {}
$summary=[ordered]@{}
foreach ($item in @(
    @{Key='CpuUsage';Unit='percent';Provider=$windows;Expected=5},
    @{Key='AvailableMemory';Unit='MiB';Provider=$windows;Expected=5},
    @{Key='CpuFrequency';Unit='MHz';Provider=$windows;Expected=5},
    @{Key='DiskThroughput';Unit='bytes/s';Provider=$windows;Expected=5},
    @{Key='GpuBusiestEngine';Unit='percent';Provider=$gpu;Expected=3}
)) {
    $observations=@(for ($i=0;$i -lt $item.Expected;$i++) {
        $rows=@($item.Provider.Samples)
        if ($i -lt $rows.Count -and $null -ne $rows[$i]) { $rows[$i].($item.Key) }
        else { $null }
    })
    $summary[$item.Key]=Get-PcInsightSampleSummary -Observations $observations -Unit $item.Unit
}
$thermal=[pscustomobject]@{ReadState='NotRequested';Readings=@();StressGate='BLOCKED'}
$thermalStarted=$null
$thermalFinished=$null
if ($IncludeAmdThermal) {
    $thermalStarted=[DateTime]::UtcNow.ToString('o')
    try { $thermal=& (Join-Path $PSScriptRoot '..\thermal-02\Invoke-AmdThermal.ps1') }
    catch { $thermal=[pscustomobject]@{ReadState='Unavailable';Reason='InvocationFailed';Readings=@();StressGate='BLOCKED'} }
    $thermalFinished=[DateTime]::UtcNow.ToString('o')
}
[pscustomobject]@{
    SchemaVersion='0.1.0';Mode='Passive';StartedAtUtc=$started;FinishedAtUtc=[DateTime]::UtcNow.ToString('o')
    Summary=[pscustomobject]$summary;WindowsSamples=$windows;GpuSamples=$gpu
    AmdThermal=$thermal;ThermalStartedAtUtc=$thermalStarted;ThermalFinishedAtUtc=$thermalFinished
    CpuPackageTemperatureStatus='NotCollected';StressGate='BLOCKED'
    Limit='Sequential samples, not synchronized or continuous. No independent calibration or global deadline. ADL entries are not physical GPU counts. Missing is not zero.'
}
