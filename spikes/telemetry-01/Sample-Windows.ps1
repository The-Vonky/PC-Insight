# Experimental bounded Windows utilization sampling; no generated workload.
[CmdletBinding()]
param(
    [ValidateRange(2,30)][int]$Samples=5,
    [ValidateRange(1,5)][int]$IntervalSec=2
)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
function Read-PcInsightMetric([object]$Value,[double]$Min,[double]$Max) {
    if ($null -eq $Value -or $Value -is [string] -or $Value -is [bool]) { return $null }
    try { $n=[double]$Value } catch { return $null }
    if ([double]::IsNaN($n) -or [double]::IsInfinity($n) -or $n -lt $Min -or $n -gt $Max) { return $null }
    return $n
}
function New-PcInsightMetric($Value,[string]$Unit,[string]$Source) {
    $state=if ($null -eq $Value) {'Unavailable'}else{'Reported'}
    [pscustomobject]@{Status=$state;Value=$Value;Unit=$Unit;Source=$Source}
}
$results=@(for ($idx=0;$idx -lt $Samples;$idx++) {
    $cpu=$null; $ram=$null; $clock=$null; $disk=$null
    $t=[DateTime]::UtcNow.ToString('o')
    try {
        $p=Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -OperationTimeoutSec 5
        $cpu=Read-PcInsightMetric $p.PercentProcessorTime 0 100
    } catch {}
    try {
        $m=Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory -OperationTimeoutSec 5
        # Committed bytes versus commit limit is not physical RAM occupancy.
        $ram=Read-PcInsightMetric $m.AvailableMBytes 0 1099511627776
    } catch {}
    try {
        $p=Get-CimInstance -ClassName Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -OperationTimeoutSec 5
        $clock=Read-PcInsightMetric $p.ProcessorFrequency 1 20000
    } catch {}
    try {
        $d=Get-CimInstance -ClassName Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -OperationTimeoutSec 5
        $disk=Read-PcInsightMetric $d.DiskBytesPersec 0 1099511627776
    } catch {}
    [pscustomobject]@{
        Index=$idx+1;StartedAtUtc=$t;FinishedAtUtc=[DateTime]::UtcNow.ToString('o')
        CpuUsage=New-PcInsightMetric $cpu 'percent' 'PerfOS_Processor.PercentProcessorTime'
        AvailableMemory=New-PcInsightMetric $ram 'MiB' 'PerfOS_Memory.AvailableMBytes'
        CpuFrequency=New-PcInsightMetric $clock 'MHz' 'ProcessorInformation.ProcessorFrequency'
        DiskThroughput=New-PcInsightMetric $disk 'bytes/s' 'PerfDisk_PhysicalDisk.DiskBytesPersec'
    }
    if ($idx -lt ($Samples-1)) { Start-Sleep -Seconds $IntervalSec }
})
[pscustomobject]@{
    SchemaVersion='0.1.0'
    Mode='Passive'
    SampleCount=$results.Count
    RequestedPauseSeconds=$IntervalSec
    Samples=$results
    ThermalStatus='NotCollected'
    GpuStatus='NotCollected'
    Limit='Sequential OS counters; not synchronized, exact frequency or benchmark. No guaranteed global deadline. Missing is not zero.'
}
