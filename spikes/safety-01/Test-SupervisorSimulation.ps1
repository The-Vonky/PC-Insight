$ErrorActionPreference='Stop'
$expected=[ordered]@{Normal='WorkerExited';Timeout='DeadlineReached';Cancel='SimulatedCancellation';ThermalFault='SimulatedThermalPolicyBlocked';SensorLoss='SimulatedThermalPolicyBlocked'}
foreach($scenario in $expected.Keys) {
    $r=& (Join-Path $PSScriptRoot 'Invoke-SupervisorSimulation.ps1') -Scenario $scenario
    $r | ConvertTo-Json -Compress
    if($r.StopReason -ne $expected[$scenario] -or -not $r.WorkerStarted -or -not $r.ExitConfirmed -or $r.StressAuthorization -ne 'BLOCKED'){throw "Failed: $scenario"}
    if($scenario -eq 'Normal') {
        if($r.TerminationRequested -or $r.ExitCode -ne 0){throw 'Unexpected normal exit.'}
    } elseif(-not $r.TerminationRequested) {throw "Termination was not requested: $scenario"}
}
Write-Host '5 supervisor simulation cases passed; stress remains BLOCKED.'
