# SAFETY-05: combine proven atomic process containment with synthetic policy events.
# This harness is separate from the fixed sleeping process tree, not a production watchdog.
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows required.' }
if (-not ('PcInsight.DescendantJobSimulation' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot '..\safety-04\DescendantJobSimulation.cs') }
. (Join-Path $PSScriptRoot '..\thermal-03\Thermal-Rules.ps1')
$scenarios=[ordered]@{
    Deadline='DeadlineReached'
    Cancellation='SimulatedCancellation'
    OverTemperature='SimulatedPolicyBlocked'
    SensorLoss='SimulatedPolicyBlocked'
    StaleReading='SimulatedPolicyBlocked'
}
foreach($scenario in $scenarios.Keys) {
    Write-Host "Scenario: $scenario"
    $owner=New-Object System.Diagnostics.Process
    $members=@(); $started=$false
    try {
        $owner.StartInfo.FileName=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $owner.StartInfo.Arguments='-NoLogo -NoProfile -NonInteractive -File "{0}"' -f (Join-Path $PSScriptRoot '..\safety-04\Tree-Worker.ps1')
        $owner.StartInfo.UseShellExecute=$false
        $owner.StartInfo.CreateNoWindow=$true
        $owner.StartInfo.RedirectStandardInput=$true
        $owner.StartInfo.RedirectStandardOutput=$true
        $owner.StartInfo.RedirectStandardError=$true
        if(-not $owner.Start()){throw 'Job owner did not start.'}
        $started=$true
        $errTask=$owner.StandardError.ReadToEndAsync()
        $ready=$owner.StandardOutput.ReadLineAsync()
        if(-not $ready.Wait(25000) -or $ready.Result -notmatch '^READY [1-9][0-9]*( [1-9][0-9]*){1,7}$'){
            if($errTask.IsCompleted -and -not [string]::IsNullOrWhiteSpace($errTask.Result)){throw ('Job worker failed: '+$errTask.Result)}
            throw 'Job tree handshake failed.'
        }
        $ids=@($ready.Result.Substring(6).Split(' ') | ForEach-Object {[int]$_})
        if(@($ids | Select-Object -Unique).Count -ne $ids.Count -or $ids -contains $owner.Id){throw 'Invalid job identity list.'}
        $expectedExe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $consoleExe=Join-Path ([Environment]::SystemDirectory) 'conhost.exe'
        for($i=0;$i -lt $ids.Count;$i++){
            $member=[System.Diagnostics.Process]::GetProcessById($ids[$i])
            $members+= $member
            $null=$member.Handle
            $expected=if($i -lt 2){$expectedExe}else{$consoleExe}
            if($member.HasExited -or ([PcInsight.DescendantJobSimulation]::GetProcessImagePath($member.Handle)) -ne $expected){throw 'Unexpected job member.'}
        }
        $watch=[System.Diagnostics.Stopwatch]::StartNew()
        $epoch=[datetimeoffset]::UtcNow
        $lastFresh=$epoch
        $reason=$null; $policyReasons=@()
        while($null -eq $reason){
            if($owner.HasExited -or @($members | Where-Object {$_.HasExited}).Count -gt 0){throw 'Unexpected early process exit.'}
            $elapsed=$watch.Elapsed.TotalSeconds
            # Synthetic clock derived from monotonic elapsed time; no actual sensor reads.
            $now=$epoch.AddSeconds($elapsed)
            if($scenario -ne 'StaleReading' -or $elapsed -lt 0.5){$lastFresh=$now}
            $temp=if($scenario -eq 'OverTemperature' -and $elapsed -ge 1){90}else{45}
            $readings=@([pscustomobject]@{Component='CpuPackage';Status='Reported';MappingVerified=$true;ProviderApproved=$true;TemperatureC=$temp;StopLimitC=80;SampledAtUtc=$lastFresh.ToString('o')})
            if($scenario -eq 'SensorLoss' -and $elapsed -ge 1){$readings=@()}
            $decision=Get-PcInsightThermalDecision -Readings $readings -RequiredComponents @('CpuPackage') -NowUtc $now -MaxAgeSeconds 1
            if($decision.Decision -ne 'PolicySatisfied'){
                $reason='SimulatedPolicyBlocked'
                $policyReasons=@($decision.Reasons)
            } elseif($scenario -eq 'Cancellation' -and $elapsed -ge 1){
                $reason='SimulatedCancellation'
            } elseif($elapsed -ge 4){
                $reason='DeadlineReached'
            } else { Start-Sleep -Milliseconds 100 }
        }
        $decisionMs=$watch.ElapsedMilliseconds
        $stopWatch=[System.Diagnostics.Stopwatch]::StartNew()
        # Closing the only harness-owned input pipe signals the job owner to dispose its job.
        $owner.StandardInput.Close()
        if(-not $owner.WaitForExit(5000)){throw 'Job owner did not exit on stop request.'}
        if($owner.ExitCode -ne 0){throw 'Unexpected job owner exit code.'}
        foreach($member in $members){
            $remaining=[math]::Max(0,5000-[int]$stopWatch.ElapsedMilliseconds)
            if(-not $member.WaitForExit($remaining)){throw 'Observed member did not exit.'}
        }
        $stopWatch.Stop()
        if($reason -ne $scenarios[$scenario]){throw "Unexpected stop reason: $scenario / $reason"}
        $requiredReason=switch($scenario){
            'OverTemperature' {'CpuPackage:LimitReached'}
            'SensorLoss' {'CpuPackage:MissingOrAmbiguous'}
            'StaleReading' {'CpuPackage:StaleOrFuture'}
            default {$null}
        }
        if($null -ne $requiredReason -and $policyReasons -notcontains $requiredReason){throw "Incorrect policy reason: $scenario"}
        [pscustomobject]@{Scenario=$scenario;StopReason=$reason;PolicyReasons=$policyReasons;JobMembersObserved=$members.Count;AllObservedMembersExited=$true;DecisionElapsedMs=$decisionMs;StopElapsedMs=$stopWatch.ElapsedMilliseconds;Mode='SyntheticSensorTreeSimulation';StressAuthorization='BLOCKED'} | ConvertTo-Json -Compress
    } finally {
        if($started){try{if(-not $owner.HasExited){$owner.StandardInput.Close();if(-not $owner.WaitForExit(2000)){$owner.Kill();$null=$owner.WaitForExit(2000)}}}catch{try{if(-not $owner.HasExited){$owner.Kill();$null=$owner.WaitForExit(2000)}}catch{}}}
        foreach($member in $members){$member.Dispose()}
        $owner.Dispose()
    }
}
Write-Host '5 integrated watchdog simulation cases passed; stress remains BLOCKED.'
