# Re-run the five previously validated rule suites, in separate PowerShell processes.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$suites=@(
    'spikes\pc-01e\Test-SpaceRules.ps1',
    'spikes\pc-01f\Test-SmartRules.ps1',
    'spikes\telemetry-01\Test-GpuRules.ps1',
    'spikes\telemetry-02\Test-SummaryRules.ps1',
    'spikes\thermal-03\Test-ThermalRules.ps1',
    'spikes\safety-01\Test-SupervisorSimulation.ps1'
)
foreach($suite in $suites) {
    Write-Host "=== $suite ==="
    & $exe -NoLogo -NoProfile -NonInteractive -File (Join-Path $root $suite)
    if($LASTEXITCODE -ne 0) { throw "Suite failed: $suite ($LASTEXITCODE)" }
}
Write-Host '6 suites completed successfully (70 rule cases + 5 supervisor cases expected).'
