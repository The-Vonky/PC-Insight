# Fixed passive workflow; invoked by desktop prototype in its own process.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][ValidateSet('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA')][string]$Profile,
    [Parameter(Mandatory=$true)][string]$RunDirectory)
$ErrorActionPreference='Stop'
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$principal=New-Object Security.Principal.WindowsPrincipal($identity)
if($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Use uma sessao sem elevacao.'}
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$run=Get-Item -LiteralPath $RunDirectory
if(-not $run.PSIsContainer -or @((Get-ChildItem -LiteralPath $run.FullName -Force)).Count -ne 0){throw 'Pasta de execucao deve estar vazia.'}
$stagePath=Join-Path $run.FullName 'stage.txt'
function Set-PcInsightStage([string]$Stage){
    $Stage | Set-Content -LiteralPath $stagePath -Encoding ASCII
}
Set-PcInsightStage 'Inventory'
$reports=Join-Path $run.FullName 'inventory'
& (Join-Path $root 'prototype\v0.1.0\PC-Insight.ps1') -Perfil $Profile -Saida $reports
$dirs=@(Get-ChildItem -LiteralPath $reports -Directory)
if($dirs.Count -ne 1){throw 'Inventario inesperado.'}
$source=Join-Path $dirs[0].FullName 'diagnostico.json'
$review=& (Join-Path $root 'spikes\pc-01e\Review-Local.ps1') -ReportPath $source -AsObject
if($review.Inventory.Profile -ne $Profile){throw 'Perfil inesperado.'}
Set-PcInsightStage 'Telemetry'
$telemetry=[pscustomobject]@{Mode='Unavailable';Reason='InvocationFailed';StressGate='BLOCKED';CpuPackageTemperatureStatus='NotCollected'}
try{$telemetry=& (Join-Path $root 'spikes\telemetry-02\Collect-Passive.ps1')}catch{}
Set-PcInsightStage 'Report'
$combined=[pscustomobject]@{
    SchemaVersion='0.1.0-experimental-combined';InventoryCollectedAt=$review.Inventory.CollectedAt;SmartStartedAtUtc=$null
    GeneratedAtUtc=[datetime]::UtcNow.ToString('o');Inventory=$review.Inventory;MemoryModulesGiB=$review.MemoryModulesGiB
    Findings=@($review.Findings);Smart=@();Cpuid=[pscustomobject]@{Status='NotRequested'};Telemetry=$telemetry
    DeviceMapping='SMART avancado e mapeamento de dispositivos nao executados neste modo.'
    Limitations=@('Inventario e telemetria coletados nesta sessao; amostras sequenciais curtas.','SMART avancado, CPUID nativo e ADL nao executados.','Temperatura da CPU nao coletada.','Sem benchmark, stress, nota ou recomendacao de compra definitiva.')
}
$combinedPath=Join-Path $run.FullName 'combined.json'
$combined | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $combinedPath -Encoding UTF8
$dashboard=& (Join-Path $root 'prototype\ux-01\Build-Dashboard.ps1') -ReportPath $combinedPath -PassThru -CollectedInCurrentRun
if($null -eq $dashboard.DashboardPath -or -not (Test-Path -LiteralPath $dashboard.DashboardPath -PathType Leaf)){throw 'Painel nao gerado.'}
[pscustomobject]@{Status='Completed';Profile=$Profile;DashboardPath=$dashboard.DashboardPath;CombinedPath=$combinedPath;StressAuthorization='BLOCKED'} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $run.FullName 'result.json') -Encoding UTF8
