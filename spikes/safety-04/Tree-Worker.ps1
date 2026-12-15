$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) { throw '64-bit Windows required.' }
Add-Type -Path (Join-Path $PSScriptRoot 'DescendantJobSimulation.cs')
try {
    [PcInsight.DescendantJobSimulation]::Run($PSScriptRoot)
} catch {
    $failure=$_.Exception
    while($null -ne $failure.InnerException){$failure=$failure.InnerException}
    [Console]::Error.WriteLine($failure.ToString())
    throw
}
