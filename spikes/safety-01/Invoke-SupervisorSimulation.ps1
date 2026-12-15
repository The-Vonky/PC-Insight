# SAFETY-01: fixed harmless sleep worker only; not a general workload launcher.
[CmdletBinding()]
param([ValidateSet('Normal','Timeout','Cancel','ThermalFault','SensorLoss')][string]$Scenario='Normal')
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
. (Join-Path $PSScriptRoot '..\thermal-03\Thermal-Rules.ps1')
$proc=New-Object System.Diagnostics.Process
$started=$false
$terminated=$false
$exitConfirmed=$false
$reason='StartFailed'
$exitCode=$null
$watch=[System.Diagnostics.Stopwatch]::StartNew()
try {
    $proc.StartInfo.FileName=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $workerSeconds=if($Scenario -eq 'Normal'){1}else{15}
    # Only a fixed command and internal constant, no caller-supplied command.
    $proc.StartInfo.Arguments='-NoLogo -NoProfile -NonInteractive -Command "Start-Sleep -Seconds {0}"' -f $workerSeconds
    $proc.StartInfo.UseShellExecute=$false
    $proc.StartInfo.CreateNoWindow=$true
    if(-not $proc.Start()){throw 'Start failed.'}
    $started=$true
    $watch.Restart()
    $deadline=if($Scenario -eq 'Normal'){10}else{3}
    while($true) {
        if($proc.HasExited){$reason='WorkerExited';break}
        $elapsed=$watch.Elapsed.TotalSeconds
        if($Scenario -eq 'Cancel' -and $elapsed -ge 1){$reason='SimulatedCancellation';break}
        $now=[datetimeoffset]::UtcNow
        $temp=if($Scenario -eq 'ThermalFault' -and $elapsed -ge 1){90}else{45}
        $readings=@([pscustomobject]@{Component='CpuPackage';Status='Reported';MappingVerified=$true;ProviderApproved=$true;TemperatureC=$temp;StopLimitC=80;SampledAtUtc=$now.ToString('o')})
        if($Scenario -eq 'SensorLoss' -and $elapsed -ge 1){$readings=@()}
        $decision=Get-PcInsightThermalDecision -Readings $readings -RequiredComponents @('CpuPackage') -NowUtc $now
        if($decision.Decision -ne 'PolicySatisfied'){$reason='SimulatedThermalPolicyBlocked';break}
        if($elapsed -ge $deadline){$reason='DeadlineReached';break}
        Start-Sleep -Milliseconds 100
    }
} catch {
    $reason='SupervisorError'
} finally {
    if($started) {
        try {
            if(-not $proc.HasExited) {
                $proc.Kill()
                $terminated=$true
            }
            $exitConfirmed=$proc.WaitForExit(3000)
            if($exitConfirmed){$exitCode=$proc.ExitCode}
        } catch { $exitConfirmed=$false }
    }
    $watch.Stop()
    $proc.Dispose()
}
[pscustomobject]@{
    Scenario=$Scenario;StopReason=$reason;WorkerStarted=$started;TerminationRequested=$terminated
    ExitConfirmed=$exitConfirmed;ExitCode=$exitCode;ElapsedMilliseconds=$watch.ElapsedMilliseconds
    Mode='HarmlessSleepWorkerWithSyntheticSensors';StressAuthorization='BLOCKED'
}
