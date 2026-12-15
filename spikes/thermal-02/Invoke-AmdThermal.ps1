# THERMAL-02: isolate the experimental AMD query in a bounded child process.
[CmdletBinding()]
param([switch]$Worker,[ValidateRange(10,90)][int]$TimeoutSec=30)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows PowerShell required.' }
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
try {
    $principal=New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Non-elevated test session required.' }
} finally { $identity.Dispose() }
if ($Worker) {
    & (Join-Path $PSScriptRoot 'Read-AmdThermal.ps1') -Read | ConvertTo-Json -Depth 6 -Compress
    return
}
$proc=New-Object System.Diagnostics.Process
$started=$false
$reason='ProcessStartFailed'
try {
    $proc.StartInfo.FileName=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $proc.StartInfo.Arguments='-NoLogo -NoProfile -NonInteractive -File "{0}" -Worker' -f $PSCommandPath
    $proc.StartInfo.WorkingDirectory=$PSScriptRoot
    $proc.StartInfo.UseShellExecute=$false
    $proc.StartInfo.CreateNoWindow=$true
    $proc.StartInfo.RedirectStandardOutput=$true
    $proc.StartInfo.RedirectStandardError=$true
    if (-not $proc.Start()) { throw 'Start failed.' }
    $started=$true
    $stdout=$proc.StandardOutput.ReadToEndAsync()
    $stderr=$proc.StandardError.ReadToEndAsync()
    $reason='ProcessTimeout'
    if (-not $proc.WaitForExit($TimeoutSec*1000)) { throw 'Timeout.' }
    if (-not $stdout.Wait(2000) -or -not $stderr.Wait(2000)) { throw 'Stream timeout.' }
    $reason='InvalidWorkerOutput'
    if ($proc.ExitCode -ne 0 -or $stderr.Result.Length -ne 0 -or [string]::IsNullOrWhiteSpace($stdout.Result) -or $stdout.Result.Length -gt 65536) { throw 'Unexpected output.' }
    $result=ConvertFrom-Json -InputObject $stdout.Result
    if ($result.Source -ne 'AMD ADL2 Overdrive5' -or $result.StressGate -ne 'BLOCKED' -or $result.ReadState -notin @('Completed','BlockedUnverifiedDriverLibrary','UnavailableInteropOrPolicyFailure')) { throw 'Unexpected report.' }
    $result | Add-Member -NotePropertyName WorkerTimeoutSeconds -NotePropertyValue $TimeoutSec
    $result
} catch {
    [pscustomobject]@{Source='AMD ADL2 Overdrive5';ReadState='Unavailable';Reason=$reason;Readings=@();StressGate='BLOCKED'}
} finally {
    if ($started) {
        try {
            if (-not $proc.HasExited) {
                $proc.Kill()
                if (-not $proc.WaitForExit(2000)) { Write-Warning 'Worker exit not confirmed; inspect Task Manager.' }
            }
        } catch { Write-Warning 'Worker termination not confirmed.' }
    }
    $proc.Dispose()
}
