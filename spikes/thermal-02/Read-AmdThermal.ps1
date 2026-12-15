# Experimental: run only on an authorized test machine, non-elevated.
[CmdletBinding()]
param([switch]$Read)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows PowerShell required.' }
$dll=Join-Path ([Environment]::SystemDirectory) 'atiadlxx.dll'
$state='NotFound'; $signature='NotChecked'; $hash=$null; $version=$null
if (Test-Path -LiteralPath $dll -PathType Leaf) {
    $state='Found'
    $signature=[string](Get-AuthenticodeSignature -LiteralPath $dll).Status
    $hash=(Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash
    $version=(Get-Item -LiteralPath $dll).VersionInfo.FileVersion
}
$results=@()
$readState='NotRequested'
if ($Read) {
    if ($state -ne 'Found' -or $signature -ne 'Valid') { $readState='BlockedUnverifiedDriverLibrary' }
    else {
        try {
            Add-Type -Path (Join-Path $PSScriptRoot 'AmdThermal.cs')
            $results=@([PcInsight.AmdThermal]::Read())
            $readState='Completed'
        } catch { $readState='UnavailableInteropOrPolicyFailure' }
    }
}
[pscustomobject]@{
    Source='AMD ADL2 Overdrive5'; LibraryPresence=$state; LibrarySignature=$signature
    LibraryVersion=$version; LibrarySha256=$hash; ReadState=$readState; Readings=$results
    CpuPackageTemperatureStatus='NotCollected'; StressGate='BLOCKED'
    Limit='No physical GPU mapping, independent accuracy or global timeout. Driver signature validity is not a safety certificate.'
}
