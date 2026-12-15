# Fixed test fixture. No workload: one direct child waits while its descendant sleeps.
$ErrorActionPreference='Stop'
$si=New-Object System.Diagnostics.ProcessStartInfo
$si.FileName=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
$si.Arguments='-NoLogo -NoProfile -NonInteractive -Command "Start-Sleep -Seconds 30"'
$si.UseShellExecute=$false
$si.CreateNoWindow=$true
$child=[System.Diagnostics.Process]::Start($si)
if($null -eq $child){throw 'Sleep descendant failed to start.'}
try {
    Start-Sleep -Seconds 30
} finally {
    $child.Dispose()
}
