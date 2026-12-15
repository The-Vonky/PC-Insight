# Read-only discovery of existing thermal providers. No third-party binary execution.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
$gpu=@()
$gpuState='Unavailable'
try {
    $gpu=@(Get-CimInstance Win32_VideoController -OperationTimeoutSec 5 -ErrorAction Stop | ForEach-Object {
        [pscustomobject]@{Name=$_.Name;DriverVersion=$_.DriverVersion}
    })
    if ($gpu.Count -gt 0) { $gpuState='Reported' }
} catch {}
$zones=@()
$zoneState='Unavailable'
$zoneReason='QueryFailedOrAccessRestricted'
try {
    $rows=@(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -OperationTimeoutSec 5 -ErrorAction Stop)
    $index=0
    $zones=@(foreach ($row in $rows) {
        $index++
        $v=$row.CurrentTemperature
        if ($null -ne $v -and $v -isnot [string] -and $v -isnot [bool]) {
            $c=([double]$v/10)-273.15
            if (-not [double]::IsNaN($c) -and -not [double]::IsInfinity($c) -and $c -ge -40 -and $c -le 150) {
                [pscustomobject]@{Zone=$index;TemperatureC=[math]::Round($c,2);Scope='ACPI thermal zone; component not mapped'}
            }
        }
    })
    if ($zones.Count -gt 0) {
        $zoneState='Reported'
        $zoneReason=$null
        if ($zones.Count -ne $rows.Count) { $zoneState='Partial'; $zoneReason='InvalidOrMissingZoneReadings' }
    } else { $zoneReason='NoPlausibleZoneReadings' }
} catch {}
$nv='NotFound'
try {
    if (Get-Command nvidia-smi.exe -CommandType Application -ErrorAction SilentlyContinue) { $nv='FoundInPath' }
    elseif (Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe')) { $nv='FoundInDefaultFolder' }
} catch { $nv='Unknown' }
[pscustomobject]@{
    SchemaVersion='0.1.0'
    Mode='PassiveProviderDiscovery'
    CollectedAtUtc=[DateTime]::UtcNow.ToString('o')
    GpuInventoryStatus=$gpuState
    GpuInventory=$gpu
    NvidiaSmiPresence=$nv
    AcpiZoneStatus=$zoneState
    AcpiZoneReason=$zoneReason
    AcpiZones=$zones
    CpuPackageTemperatureStatus='NotCollected'
    GpuTemperatureStatus='NotCollected'
    ExternalExecution='NOT_RUN'
    StressGate='BLOCKED'
    Limit='ACPI zones are not CPU package or GPU sensors. Provider presence does not verify safety or availability. No load testing.'
}
