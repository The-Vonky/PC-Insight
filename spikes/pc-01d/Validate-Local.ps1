# PC-Insight PC-01D: local validation of the preserved v0.1.0 pilot.
# Run as a standard user on an authorized Windows machine.
[CmdletBinding()]
param(
    [ValidateSet('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA')]
    [string]$Perfil='Contabilidade',
    [ValidateRange(30,600)]
    [int]$TimeoutSec=180
)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$principal=New-Object Security.Principal.WindowsPrincipal($identity)
if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Use a non-elevated PowerShell session.'
}
$root=Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$pilot=Join-Path $root 'prototype\v0.1.0\PC-Insight.ps1'
if (-not (Test-Path -LiteralPath $pilot -PathType Leaf)) { throw 'Pilot not found.' }
$exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Windows PowerShell 5.1 not found.' }
# Local output outside the repository; no upload, no installer, no driver.
$local=[Environment]::GetFolderPath('LocalApplicationData')
if ([string]::IsNullOrWhiteSpace($local)) { throw 'Local application data unavailable.' }
$run=Join-Path $local ('PCInsight\Validation\'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
$stdout=Join-Path $run 'stdout.txt'
$stderr=Join-Path $run 'stderr.txt'
$reportRoot=Join-Path $run 'reports'
$argLine='-NoLogo -NoProfile -NonInteractive -File "{0}" -Perfil {1} -Saida "{2}"' -f $pilot,$Perfil,$reportRoot
$proc=$null
try {
    $proc=Start-Process -FilePath $exe -ArgumentList $argLine -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
    # Windows PowerShell 5.1: retain the process handle before waiting (PowerShell #5421).
    $null = $proc.Handle
    if (-not $proc.WaitForExit($TimeoutSec*1000)) {
        try { if (-not $proc.HasExited) { $proc.Kill() } } catch { Write-Warning 'Could not stop collector; check Task Manager.' }
        if (-not $proc.WaitForExit(5000)) { Write-Warning 'Collector exit not confirmed.' }
        throw "Collector timeout. Partial local files may remain: $run"
    }
    $exitCode = $proc.ExitCode
    if ($null -eq $exitCode) { throw "Collector exit code unavailable. Check local logs and reports: $run" }
    if ($exitCode -ne 0) { throw "Collector failed (exit $exitCode). Check local logs: $run" }
} finally {
    if ($null -ne $proc) { $proc.Dispose() }
}
$folders=@(Get-ChildItem -LiteralPath $reportRoot -Directory)
if ($folders.Count -ne 1) { throw "Unexpected report count: $run" }
$json=Join-Path $folders[0].FullName 'diagnostico.json'
$html=Join-Path $folders[0].FullName 'diagnostico.html'
foreach ($file in @($json,$html)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Report missing: $file" }
    $size=(Get-Item -LiteralPath $file).Length
    if ($size -le 0 -or $size -gt 20MB) { throw "Unexpected report size: $file" }
}
$data=Get-Content -LiteralPath $json -Raw | ConvertFrom-Json
$i=$data.Inventory
if ($null -eq $i -or $i.SchemaVersion -ne '0.1.0' -or $i.Profile -ne $Perfil) { throw 'Invalid pilot report identity.' }
if ($i.Benchmarks -ne 'Nao executados' -or $i.StressTests -ne 'Nao executados') { throw 'Unexpected active tests in report.' }
if ($null -eq $data.Findings -or $null -eq $data.Limitations) { throw 'Report sections missing.' }
$names=@('CPU','System','Motherboard','BIOS','OS','MemoryModules','MemoryArrays','GPU','Battery','PhysicalDisks','Volumes','Whea')
$coverage=@(foreach ($name in $names) {
    $probe=$i.PSObject.Properties[$name]
    if ($null -eq $probe -or $null -eq $probe.Value) { throw "Missing probe: $name" }
    $state=$probe.Value.Status
    if ($state -notin @('OK','Indisponivel')) { throw "Invalid probe status: $name" }
    if ($state -eq 'OK' -and $null -eq $probe.Value.Data) { throw "OK without data: $name" }
    if ($state -eq 'Indisponivel' -and $null -ne $probe.Value.Data) { throw "Unavailable with data: $name" }
    [pscustomobject]@{ Probe=$name; Status=$state }
})
$summary=[pscustomobject]@{
    Validation='REPORT_STRUCTURE_OK'
    HardwareAccuracy='NOT_VALIDATED'
    Profile=$Perfil
    CollectedAt=$i.CollectedAt
    ProbesWithData=@($coverage | Where-Object Status -eq 'OK').Count
    ProbesUnavailable=@($coverage | Where-Object Status -eq 'Indisponivel').Count
    Coverage=$coverage
}
$summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $run 'validation.json') -Encoding UTF8
$coverage | Format-Table -AutoSize
Write-Host "Local report: $html"
Write-Host "Validation: $(Join-Path $run 'validation.json')"
Write-Host 'Structure only: no claim of hardware health or accuracy.'
