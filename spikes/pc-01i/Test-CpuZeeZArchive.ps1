# PC-01I: inspect the approved release archive without extracting or executing it.
[CmdletBinding()]
param([string]$ZipPath=(Join-Path $env:USERPROFILE 'Downloads\cpuzeez-1.1.0-windows-x64-portable.zip'))
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
$expected='B6C36E4CAE906995B6ED65109FF498BB64DBA7B4544A0CCFCD6B704923770BB5'
$file=Get-Item -LiteralPath $ZipPath
if ($file.PSIsContainer -or $file.Length -ne 14511208) { throw 'Unexpected archive size.' }
# Hold the same file open without write or delete sharing through hashing and inspection.
$stream=[System.IO.File]::Open($file.FullName,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::Read)
$archive=$null
$sha=[System.Security.Cryptography.SHA256]::Create()
try {
    $hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')
    if ($hash -ne $expected) { throw 'Archive hash mismatch.' }
    $stream.Position=0
    Add-Type -AssemblyName System.IO.Compression
    $archive=New-Object System.IO.Compression.ZipArchive($stream,[System.IO.Compression.ZipArchiveMode]::Read,$true)
    $entries=@(foreach ($e in $archive.Entries) {
        [pscustomobject]@{Name=$e.FullName;Bytes=$e.Length}
    })
    $exe=@($entries | Where-Object Name -eq 'cpuzeez.exe')
    if ($exe.Count -ne 1 -or $exe[0].Bytes -le 0) { throw 'Expected executable not found at archive root.' }
    $registryState='NotFound'
    try {
        $keys=@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO')
        foreach ($key in $keys) {
            if (Test-Path -LiteralPath $key -ErrorAction Stop) { $registryState='Found' }
        }
    } catch { $registryState='Unknown' }
    $libraryState='NotFound'
    try {
        $candidates=@(Join-Path $env:ProgramFiles 'PawnIO\PawnIOLib.dll')
        foreach ($key in $keys) {
            if (Test-Path -LiteralPath $key -ErrorAction Stop) {
                $loc=(Get-ItemProperty -LiteralPath $key -ErrorAction Stop).InstallLocation
                if (-not [string]::IsNullOrWhiteSpace($loc)) {
                    # Do not resolve arbitrary UNC paths supplied by registry entries.
                    $libraryState='RegistryLocationNeedsReview'
                }
            }
        }
        foreach ($candidate in $candidates) {
            if (Test-Path -LiteralPath $candidate -ErrorAction Stop) { $libraryState='Found' }
        }
    } catch { $libraryState='Unknown' }
    $serviceState='Unknown'
    try {
        $drivers=@(Get-CimInstance Win32_SystemDriver -Filter "Name LIKE '%PawnIO%' OR DisplayName LIKE '%PawnIO%'" -OperationTimeoutSec 10 -ErrorAction Stop)
        if ($drivers.Count -eq 0) { $serviceState='NotFound' } else { $serviceState='Found' }
    } catch {}
    [pscustomobject]@{
        ArchiveHashVerified=$true
        ArchiveBytes=$file.Length
        Entries=$entries
        PawnIORegistry=$registryState
        PawnIOLibrary=$libraryState
        PawnIODriverQuery=$serviceState
        Execution='NOT_RUN'
        Limitation='Absence in these checks does not prove no driver or privileged access. No binary executed or extracted.'
    }
} finally {
    if ($null -ne $archive) { $archive.Dispose() }
    $sha.Dispose()
    $stream.Dispose()
}
