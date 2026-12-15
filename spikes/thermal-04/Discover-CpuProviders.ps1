# Read-only CPU thermal provider discovery. No driver loading, installation or sensor calls.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
$rootStatus='Unavailable'
$names=@()
try {
    $names=@(Get-CimInstance -Namespace root -ClassName __NAMESPACE -OperationTimeoutSec 5 -ErrorAction Stop | ForEach-Object {$_.Name})
    $rootStatus='Reported'
} catch {}
$providers=@(foreach($name in @('LibreHardwareMonitor','OpenHardwareMonitor','Intel','Intel_ME')){
    $presence=if($rootStatus -ne 'Reported'){'Unknown'}elseif($names -contains $name){'Present'}else{'NotObserved'}
    [pscustomobject]@{Namespace=$name;Presence=$presence}
})
$drivers=@()
$driverState='Unavailable'
try {
    $rows=@(Get-CimInstance -ClassName Win32_SystemDriver -OperationTimeoutSec 5 -ErrorAction Stop)
    $drivers=@($rows | Where-Object {
        $_.Name -ne 'IpFilterDriver' -and ($_.Name -match '^(PawnIO|WinRing0|IntelPowerGadget|EnergyDriver|ESIF|DPTF)([0-9_].*)?$|^ipf(?:_.*|svc|driver|acpi|cpu|uf|lf)?$' -or
        $_.DisplayName -match 'Intel.*(Dynamic Tuning|Dynamic Platform and Thermal|Power Gadget|Innovation Platform Framework)')
    } | ForEach-Object {
        [pscustomobject]@{Name=$_.Name;State=$_.State;Started=$_.Started;StartMode=$_.StartMode}
    })
    $driverState='Reported'
} catch {}
$bases=@($env:ProgramFiles,[Environment]::GetEnvironmentVariable('ProgramFiles(x86)')) | Where-Object {$_} | Select-Object -Unique
$gadget=@(foreach($base in $bases) {
    foreach($relative in @('Intel\Power Gadget 3.6\EnergyLib64.dll','Intel\Power Gadget 3.5\EnergyLib64.dll','Intel\Power Gadget 3.0\EnergyLib64.dll')){
        try {
            $file=Join-Path $base $relative
            if(Test-Path -LiteralPath $file -PathType Leaf){
                [pscustomobject]@{Candidate=$relative;Presence='Present'}
            }
        } catch {}
    }
})
[pscustomobject]@{
    Mode='ReadOnlyDiscovery';CollectedAtUtc=[datetime]::UtcNow.ToString('o')
    NamespaceQueryStatus=$rootStatus;CandidateNamespaces=$providers
    DriverInventoryStatus=$driverState;CandidateDrivers=$drivers
    IntelEnergyLibKnownPathsFound=$gadget
    CpuPackageTemperatureStatus='NotCollected';StressAuthorization='BLOCKED'
    Limit='Presence only, non-exhaustive; no provider methods or third-party sensor queries, no driver loading. NotObserved does not prove absence.'
}
