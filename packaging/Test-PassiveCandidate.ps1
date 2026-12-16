# Parse runtime, run pure rules, render synthetic report only.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$m=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'portable-manifest.json') -Raw | ConvertFrom-Json
foreach($relative in $m.files){
    $path=Join-Path $root $relative
    if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing: $relative"}
    if($relative.EndsWith('.ps1')){
        $tokens=$null;$errors=$null
        $null=[System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
        if($errors.Count -gt 0){throw "Syntax error: $relative / $($errors[0].Message)"}
    }
}
$exe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
foreach($relative in @('spikes\pc-01e\Test-SpaceRules.ps1','spikes\telemetry-01\Test-GpuRules.ps1','spikes\telemetry-02\Test-SummaryRules.ps1','spikes\assess-01\Test-AssessmentRules.ps1','spikes\pc-01f\Test-SmartRules.ps1')){
    & $exe -NoLogo -NoProfile -NonInteractive -File (Join-Path $root $relative)
    if($LASTEXITCODE -ne 0){throw "Rule suite failed: $relative"}
}
# Compile the job wrapper without attaching this test process or accessing hardware.
Add-Type -Path (Join-Path $root 'prototype\desktop-01\PassiveProviderJob.cs')
if([PcInsight.PassiveProviderJob]::ConfirmAttached()){throw 'Unexpected provider job.'}
$blocked=$false
try { & (Join-Path $root 'prototype\desktop-01\Read-OptionalProviders.ps1') -Inventory ([pscustomobject]@{}) | Out-Null }
catch { if($_.Exception.Message -eq 'Provider job membership required.'){$blocked=$true}else{throw} }
if(-not $blocked){throw 'Uncontained optional providers were not blocked.'}
$folder=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('PCInsight\CandidateChecks\'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $folder | Out-Null
$fixture=Join-Path $folder 'fixture.json'
$report=[pscustomobject]@{
    SchemaVersion='0.1.0-experimental-combined';InventoryCollectedAt='2026-01-01T00:00:00Z';MemoryModulesGiB=16
    Inventory=[pscustomobject]@{Profile='Contabilidade';CPU=[pscustomobject]@{Status='OK';Data=@([pscustomobject]@{Name='<script>pcinsight-fixture</script>';NumberOfCores=6;NumberOfLogicalProcessors=6})};Volumes=[pscustomobject]@{Status='OK';Data=@([pscustomobject]@{Drive='C:';FreePercent=1.9;FreeBytes=2147483648;SizeGiB=110;FileSystem='NTFS'})}}
    Findings=@([pscustomobject]@{Priority='Alta';Component='Espaco em disco';Evidence='Fixture';Action='Investigar'})
    Smart=@();SmartState='NotConfigured';OptionalProvidersState='BlockedContainment';Cpuid=[pscustomobject]@{Status='Unavailable';Reason='SyntheticFixture'};Telemetry=[pscustomobject]@{Mode='Unavailable';CpuPackageTemperatureStatus='NotCollected';StressGate='BLOCKED'}
    Limitations=@('Synthetic fixture; not a hardware measurement.')
}
$report | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $fixture -Encoding UTF8
$result=& (Join-Path $root 'prototype\ux-01\Build-Dashboard.ps1') -ReportPath $fixture -PassThru
$html=Get-Content -LiteralPath $result.DashboardPath -Raw
if($html.Contains('<script>pcinsight-fixture</script>') -or -not $html.Contains('&lt;script&gt;pcinsight-fixture&lt;/script&gt;')){throw 'HTML escaping check failed.'}
if(-not $html.Contains('width:98.1%') -or -not $html.Contains('Indeterminada')){throw 'Expected passive presentation missing.'}
if(-not $html.Contains('Bloqueado: conten&ccedil;&atilde;o n&atilde;o confirmada') -or -not $html.Contains('SyntheticFixture')){throw 'Missing optional provider states.'}
if(-not $html.Contains('Stress bloqueado')){throw 'Stress lock presentation missing.'}
Write-Host 'Passive candidate smoke passed. 69 prior-rule cases plus runtime syntax and synthetic dashboard checks; no hardware queried.'
