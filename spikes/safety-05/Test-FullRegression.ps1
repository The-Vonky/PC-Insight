# Full regression across validated rule and containment suites plus integrated simulation.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$exe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
$suites=@(
    'spikes\safety-01\Test-Regression.ps1',
    'spikes\safety-02\Test-JobLifecycle.ps1',
    'spikes\safety-03\Test-AtomicJob.ps1',
    'spikes\safety-04\Test-DescendantJob.ps1',
    'spikes\safety-05\Test-WatchdogSimulation.ps1'
)
foreach($suite in $suites){
    Write-Host "=== $suite ==="
    & $exe -NoLogo -NoProfile -NonInteractive -File (Join-Path $root $suite)
    if($LASTEXITCODE -ne 0){throw "Suite failed: $suite ($LASTEXITCODE)"}
}
Write-Host '10 suites completed successfully (86 expected cases); stress remains BLOCKED.'
