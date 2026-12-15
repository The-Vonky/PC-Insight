$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows required.' }
foreach ($scenario in @('GracefulClose','AbruptSupervisorExit')) {
    $parent=New-Object System.Diagnostics.Process
    $child=$null; $started=$false
    try {
        $parent.StartInfo.FileName=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $parent.StartInfo.Arguments='-NoLogo -NoProfile -NonInteractive -File "{0}"' -f (Join-Path $PSScriptRoot 'Atomic-Worker.ps1')
        $parent.StartInfo.UseShellExecute=$false
        $parent.StartInfo.CreateNoWindow=$true
        $parent.StartInfo.RedirectStandardInput=$true
        $parent.StartInfo.RedirectStandardOutput=$true
        $parent.StartInfo.RedirectStandardError=$true
        if (-not $parent.Start()) { throw 'Worker start failed.' }
        $started=$true
        $errTask=$parent.StandardError.ReadToEndAsync()
        $ready=$parent.StandardOutput.ReadLineAsync()
        if (-not $ready.Wait(20000) -or $ready.Result -notmatch '^READY ([1-9][0-9]*)$') {
            if($errTask.IsCompleted -and -not [string]::IsNullOrWhiteSpace($errTask.Result)) { throw ('Job worker failed: '+$errTask.Result) }
            throw 'Job assignment handshake failed.'
        }
        $child= [System.Diagnostics.Process]::GetProcessById([int]$Matches[1])
        $null=$child.Handle # retain process handle before parent exits
        if($child.HasExited -or $parent.HasExited) { throw 'Processes not alive before test.' }
        if($child.ProcessName -ne 'powershell') { throw 'Unexpected child executable.' }
        $watch=[System.Diagnostics.Stopwatch]::StartNew()
        if($scenario -eq 'GracefulClose') { $parent.StandardInput.Close() }
        else { $parent.Kill() }
        if(-not $parent.WaitForExit(5000)) { throw 'Supervisor did not exit.' }
        if(-not $child.WaitForExit(5000)) { throw 'Job child exit not confirmed.' }
        if($scenario -eq 'GracefulClose' -and $parent.ExitCode -ne 0) { throw 'Unexpected graceful exit code.' }
        $watch.Stop()
        [pscustomobject]@{Scenario=$scenario;AtomicJobMembershipConfirmed=$true;SupervisorExited=$true;ChildExitConfirmed=$true;ObservedElapsedMilliseconds=$watch.ElapsedMilliseconds;StressAuthorization='BLOCKED'} | ConvertTo-Json -Compress
    } finally {
        if($started) {
            try { if(-not $parent.HasExited) { $parent.StandardInput.Close(); if(-not $parent.WaitForExit(2000)) { $parent.Kill(); $null=$parent.WaitForExit(2000) } } } catch {}
        }
        if($null -ne $child){$child.Dispose()}
        $parent.Dispose()
    }
}
Write-Host '2 atomic Job Object lifecycle cases passed; stress remains BLOCKED.'
