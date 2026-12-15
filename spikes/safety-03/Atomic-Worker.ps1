$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows required.' }
Add-Type -Path (Join-Path $PSScriptRoot 'AtomicJobSimulation.cs')
[PcInsight.AtomicJobSimulation]::Run()
