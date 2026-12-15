$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows required.' }
if (-not ('PcInsight.DescendantJobSimulation' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'DescendantJobSimulation.cs') }
foreach ($scenario in @('GracefulClose','AbruptSupervisorExit')) {
    Write-Host "Scenario: $scenario"
    $supervisor=New-Object System.Diagnostics.Process
    $members=@(); $started=$false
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
        if(-not $ready.Wait(25000) -or $ready.Result -notmatch '^READY [1-9][0-9]*( [1-9][0-9]*){1,7}$'){
            if($errTask.IsCompleted -and -not [string]::IsNullOrWhiteSpace($errTask.Result)){throw ('Job worker failed: '+$errTask.Result)}
            throw 'Process tree handshake failed.'
        }
        $ids=@($ready.Result.Substring(6).Split(' ') | ForEach-Object {[int]$_})
        if(@($ids | Select-Object -Unique).Count -ne $ids.Count -or $ids -contains $supervisor.Id){throw 'Invalid process identity list.'}
        $expectedExe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $consoleExe=Join-Path ([Environment]::SystemDirectory) 'conhost.exe'
        for($i=0;$i -lt $ids.Count;$i++){
            $member=[System.Diagnostics.Process]::GetProcessById($ids[$i])
            $members+= $member
            $null=$member.Handle
            if($member.HasExited){throw 'Job member exited before test.'}
            $expected=if($i -lt 2){$expectedExe}else{$consoleExe}
            if(([PcInsight.DescendantJobSimulation]::GetProcessImagePath($member.Handle)) -ne $expected){throw ('Unexpected member image: '+$member.ProcessName)}
        }
        if($supervisor.HasExited){throw 'Supervisor exited before test.'}
        $watch=[System.Diagnostics.Stopwatch]::StartNew()
        if($scenario -eq 'GracefulClose'){$supervisor.StandardInput.Close()}else{$supervisor.Kill()}
        if(-not $supervisor.WaitForExit(5000)){throw 'Supervisor exit not confirmed.'}
        foreach($member in $members){
            $remaining=[math]::Max(0,5000-[int]$watch.ElapsedMilliseconds)
            if(-not $member.WaitForExit($remaining)){throw 'Observed job member exit not confirmed.'}
        }
        if($scenario -eq 'GracefulClose' -and $supervisor.ExitCode -ne 0){throw 'Unexpected graceful exit code.'}
        $watch.Stop()
        [pscustomobject]@{Scenario=$scenario;JobMembersObserved=$members.Count;ConsoleHostsObserved=($members.Count-2);SupervisorExited=$true;DirectChildExitConfirmed=$true;DescendantExitConfirmed=$true;AllObservedMembersExited=$true;ObservedElapsedMilliseconds=$watch.ElapsedMilliseconds;StressAuthorization='BLOCKED'} | ConvertTo-Json -Compress
    } finally {
        if($started){try{if(-not $supervisor.HasExited){$supervisor.StandardInput.Close();if(-not $supervisor.WaitForExit(2000)){$supervisor.Kill();$null=$supervisor.WaitForExit(2000)}}}catch{}}
        foreach($member in $members){$member.Dispose()}
        $supervisor.Dispose()
    }
}
Write-Host '2 descendant Job Object lifecycle cases passed; stress remains BLOCKED.'
