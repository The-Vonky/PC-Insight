$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows required.' }
foreach ($scenario in @('GracefulClose','AbruptSupervisorExit')) {
    $supervisor=New-Object System.Diagnostics.Process
    $direct=$null; $descendant=$null; $started=$false
    try {
        $supervisor.StartInfo.FileName=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $supervisor.StartInfo.Arguments='-NoLogo -NoProfile -NonInteractive -File "{0}"' -f (Join-Path $PSScriptRoot 'Tree-Worker.ps1')
        $supervisor.StartInfo.UseShellExecute=$false
        $supervisor.StartInfo.CreateNoWindow=$true
        $supervisor.StartInfo.RedirectStandardInput=$true
        $supervisor.StartInfo.RedirectStandardOutput=$true
        $supervisor.StartInfo.RedirectStandardError=$true
        if(-not $supervisor.Start()){throw 'Supervisor failed to start.'}
        $started=$true
        $errTask=$supervisor.StandardError.ReadToEndAsync()
        $ready=$supervisor.StandardOutput.ReadLineAsync()
        if(-not $ready.Wait(25000) -or $ready.Result -notmatch '^READY ([1-9][0-9]*) ([1-9][0-9]*)$'){
            if($errTask.IsCompleted -and -not [string]::IsNullOrWhiteSpace($errTask.Result)){throw ('Job worker failed: '+$errTask.Result)}
            throw 'Process tree handshake failed.'
        }
        $directId=[int]$Matches[1]; $descendantId=[int]$Matches[2]
        if($directId -eq $descendantId){throw 'Duplicate process identity.'}
        $direct=[System.Diagnostics.Process]::GetProcessById($directId)
        $descendant=[System.Diagnostics.Process]::GetProcessById($descendantId)
        $null=$direct.Handle; $null=$descendant.Handle
        if($direct.HasExited -or $descendant.HasExited -or $supervisor.HasExited){throw 'Process tree not alive before test.'}
        $expectedExe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        if($direct.MainModule.FileName -ne $expectedExe -or $descendant.MainModule.FileName -ne $expectedExe){
            throw ('Unexpected test process: direct={0}; descendant={1}' -f $direct.ProcessName,$descendant.ProcessName)
        }
        $watch=[System.Diagnostics.Stopwatch]::StartNew()
        if($scenario -eq 'GracefulClose'){$supervisor.StandardInput.Close()}else{$supervisor.Kill()}
        if(-not $supervisor.WaitForExit(5000)){throw 'Supervisor exit not confirmed.'}
        if(-not $direct.WaitForExit(5000)){throw 'Direct child exit not confirmed.'}
        if(-not $descendant.WaitForExit(5000)){throw 'Descendant exit not confirmed.'}
        if($scenario -eq 'GracefulClose' -and $supervisor.ExitCode -ne 0){throw 'Unexpected graceful exit code.'}
        $watch.Stop()
        [pscustomobject]@{Scenario=$scenario;JobMembersObserved=2;SupervisorExited=$true;DirectChildExitConfirmed=$true;DescendantExitConfirmed=$true;ObservedElapsedMilliseconds=$watch.ElapsedMilliseconds;StressAuthorization='BLOCKED'} | ConvertTo-Json -Compress
    } finally {
        if($started){try{if(-not $supervisor.HasExited){$supervisor.StandardInput.Close();if(-not $supervisor.WaitForExit(2000)){$supervisor.Kill();$null=$supervisor.WaitForExit(2000)}}}catch{}}
        if($null -ne $direct){$direct.Dispose()}
        if($null -ne $descendant){$descendant.Dispose()}
        $supervisor.Dispose()
    }
}
Write-Host '2 descendant Job Object lifecycle cases passed; stress remains BLOCKED.'
