# UX-01: local, read-only review of an existing combined report.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ReportPath,
    [ValidateSet('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA')][string]$Profile,
    [switch]$Open,
    [switch]$PassThru,
    [switch]$CollectedInCurrentRun
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
. (Join-Path $PSScriptRoot '..\..\spikes\assess-01\Assessment-Rules.ps1')
$file=Get-Item -LiteralPath $ReportPath
if($file.PSIsContainer -or $file.Length -le 0 -or $file.Length -gt 20MB){throw 'Invalid report file.'}
$r=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
if($r.SchemaVersion -ne '0.1.0-experimental-combined' -or $null -eq $r.Inventory){throw 'Unsupported combined report.'}
if([string]::IsNullOrWhiteSpace($Profile)){$Profile=$r.Inventory.Profile}
$a=Get-PcInsightProfileAssessment -Combined $r -Profile $Profile
$sourceLabel=if($CollectedInCurrentRun){'Coleta realizada nesta sess&atilde;o'}else{'Relat&oacute;rio salvo, sem nova coleta'}
function ConvertTo-PcInsightDashboardText($v){
    if($null -eq $v -or [string]::IsNullOrWhiteSpace([string]$v)){return 'N/D'}
    [System.Net.WebUtility]::HtmlEncode([string]$v)
}
function Get-PcInsightDashboardLabel($v){
    switch -Exact ([string]$v){
        'MeetsHeuristicReference' {'Atende a referencia inicial'}
        'BelowHeuristicReference' {'Abaixo da referencia inicial'}
        'HighMeanNotObserved' {'Media elevada nao observada'}
        'HighObservedUsage' {'Uso elevado observado'}
        'LowAvailableMemoryObserved' {'Pouca memoria disponivel observada'}
        'LowAvailableMemoryNotObserved' {'Pouca memoria nao observada'}
        'Reported' {'Coletado'}
        'Partial' {'Parcial'}
        'Unavailable' {'Indisponivel'}
        'Unknown' {'Indeterminado'}
        'NotCollected' {'N&atilde;o coletado'}
        'NotRequested' {'N&atilde;o solicitado'}
        'NotConfigured' {'Sem configura&ccedil;&atilde;o autorizada'}
        'BlockedInvalidApproval' {'Bloqueado: aprova&ccedil;&atilde;o local inv&aacute;lida'}
        'BlockedContainment' {'Bloqueado: conten&ccedil;&atilde;o n&atilde;o confirmada'}
        'Attempted' {'Coleta tentada; confira a cobertura'}
        'CpuUsage' {'Uso da CPU'}
        'AvailableMemory' {'Mem&oacute;ria dispon&iacute;vel'}
        'CpuFrequency' {'Frequ&ecirc;ncia da CPU'}
        'DiskThroughput' {'Transfer&ecirc;ncia de disco'}
        'GpuBusiestEngine' {'Motor de GPU mais ocupado'}
        'percent' {'%'}
        default {ConvertTo-PcInsightDashboardText $v}
    }
}
function New-PcInsightDashboardCell($v){'<td>{0}</td>' -f (ConvertTo-PcInsightDashboardText $v)}
function New-PcInsightDashboardEmptyRow([int]$n){'<tr><td colspan="{0}" class="muted">Sem dados disponiveis.</td></tr>' -f $n}
$cpus=@($r.Inventory.CPU.Data | Where-Object {$null -ne $_})
$gpus=@($r.Inventory.GPU.Data | Where-Object {$null -ne $_})
$cpuNames=ConvertTo-PcInsightDashboardText (($cpus | ForEach-Object {$_.Name}) -join ' / ')
$gpuNames=ConvertTo-PcInsightDashboardText (($gpus | ForEach-Object {$_.Name}) -join ' / ')
$cpuSpec=ConvertTo-PcInsightDashboardText (($cpus | ForEach-Object {'{0} nucleos / {1} threads' -f $_.NumberOfCores,$_.NumberOfLogicalProcessors}) -join ' / ')
$board=ConvertTo-PcInsightDashboardText (($r.Inventory.Motherboard.Data | ForEach-Object {'{0} {1}' -f $_.Manufacturer,$_.Product}) -join ' / ')
$memory=if(Test-PcInsightAssessmentNumber $a.InstalledModuleGiB 0.125 1048576){'{0} GiB' -f (ConvertTo-PcInsightDashboardText $a.InstalledModuleGiB)}else{'N/D'}
# Reuse the validated space policy, preserving unknown values.
. (Join-Path $PSScriptRoot '..\..\spikes\pc-01e\Space-Rules.ps1')
$volumeCards=@(foreach($v in $r.Inventory.Volumes.Data){
    if($null -eq $v){continue}
    $pct=Get-PcInsightFreePercent $v.FreePercent
    $priority=Get-PcInsightSpacePriority $v.FreePercent
    $cls=switch($priority){'Alta'{'high'};'Investigar'{'review'};default{'neutral'}}
    $bar=''
    $freeText='N/D'
    if($null -ne $pct){
        $used=100-$pct
        $width=$used.ToString('0.####',[Globalization.CultureInfo]::InvariantCulture)
        $freeText=($pct.ToString('0.0',[Globalization.CultureInfo]::GetCultureInfo('pt-BR')))+'% livre'
        $bar='<div class="capacity-track" aria-hidden="true"><div class="capacity-fill {0}" style="width:{1}%"></div></div>' -f $cls,$width
    }
    $gib='N/D'
    if(Test-PcInsightAssessmentNumber $v.FreeBytes 0 ([double]::MaxValue)){
        $gib=([double]$v.FreeBytes/1GB).ToString('0.00',[Globalization.CultureInfo]::GetCultureInfo('pt-BR'))+' GiB livres'
    }
    '<section class="card"><div class="label">Volume {0}</div><div class="value">{1}</div>{2}<p class="small">{3} &middot; {4}</p></section>' -f (ConvertTo-PcInsightDashboardText $v.Drive),(ConvertTo-PcInsightDashboardText $freeText),$bar,(ConvertTo-PcInsightDashboardText $gib),(ConvertTo-PcInsightDashboardText $priority)
})
if($volumeCards.Count -eq 0){$volumeCards=@('<section class="card muted">Volumes indispon&iacute;veis.</section>')}
$findings=@(foreach($f in $r.Findings){
    if($null -ne $f){'<tr>{0}{1}{2}{3}</tr>' -f (New-PcInsightDashboardCell $f.Priority),(New-PcInsightDashboardCell $f.Component),(New-PcInsightDashboardCell $f.Evidence),(New-PcInsightDashboardCell $f.Action)}
})
if($findings.Count -eq 0){$findings=@(New-PcInsightDashboardEmptyRow 4)}
$volumes=@(foreach($v in $r.Inventory.Volumes.Data){
    if($null -ne $v){'<tr>{0}{1}{2}{3}</tr>' -f (New-PcInsightDashboardCell $v.Drive),(New-PcInsightDashboardCell $v.SizeGiB),(New-PcInsightDashboardCell $v.FreePercent),(New-PcInsightDashboardCell $v.FileSystem)}
})
if($volumes.Count -eq 0){$volumes=@(New-PcInsightDashboardEmptyRow 4)}
$physicalDisks=@(foreach($d in $r.Inventory.PhysicalDisks.Data){
    if($null -ne $d){
        $reliability=if($null -eq $d.Reliability){'Indisponivel'}else{$d.Reliability.Status}
        '<tr>{0}{1}{2}{3}{4}{5}</tr>' -f (New-PcInsightDashboardCell $d.DeviceId),(New-PcInsightDashboardCell $d.Model),(New-PcInsightDashboardCell $d.SizeGiB),(New-PcInsightDashboardCell $d.BusType),(New-PcInsightDashboardCell $d.HealthStatus),(New-PcInsightDashboardCell $reliability)
    }
})
if($physicalDisks.Count -eq 0){$physicalDisks=@(New-PcInsightDashboardEmptyRow 6)}
$disks=@(foreach($d in $r.Smart){
    if($null -ne $d){
        $state=if($null -ne $d.Summary){$d.Summary.Estado}else{$d.Estado}
        $coverage=if($null -eq $d.Summary){'Indisponivel'}elseif($d.Summary.LeituraIncompleta -eq $true){'Parcial'}else{'Sem erro de leitura sinalizado'}
        '<tr>{0}{1}{2}{3}{4}{5}</tr>' -f (New-PcInsightDashboardCell $d.Device),(New-PcInsightDashboardCell $d.ModelIdentificado),(New-PcInsightDashboardCell $state),(New-PcInsightDashboardCell $coverage),(New-PcInsightDashboardCell $d.Summary.Metricas.TemperaturaC),(New-PcInsightDashboardCell $d.Summary.Metricas.HorasLigado)
    }
})
if($disks.Count -eq 0){$disks=@(New-PcInsightDashboardEmptyRow 6)}
$metrics=@(foreach($p in $r.Telemetry.Summary.PSObject.Properties){
    if($null -ne $p.Value){
        $m=$p.Value
        '<tr><td>{0}</td><td>{1}</td>{2}{3}{4}{5}<td>{6}</td></tr>' -f (Get-PcInsightDashboardLabel $p.Name),(Get-PcInsightDashboardLabel $m.Status),(New-PcInsightDashboardCell ('{0}/{1}' -f $m.Reported,$m.Total)),(New-PcInsightDashboardCell $m.Minimum),(New-PcInsightDashboardCell $m.Mean),(New-PcInsightDashboardCell $m.Maximum),(Get-PcInsightDashboardLabel $m.Unit)
    }
})
if($metrics.Count -eq 0){$metrics=@(New-PcInsightDashboardEmptyRow 7)}
$thermal=@(foreach($g in $r.Telemetry.AmdThermal.Readings){
    if($null -ne $g){'<tr>{0}{1}<td>{2}</td>{3}</tr>' -f (New-PcInsightDashboardCell $g.Ordinal),(New-PcInsightDashboardCell $g.PciGroupHint),(Get-PcInsightDashboardLabel $g.Status),(New-PcInsightDashboardCell $g.TemperatureC)}
})
if($thermal.Count -eq 0){$thermal=@(New-PcInsightDashboardEmptyRow 4)}
$actions=@(foreach($x in $a.NextActions){'<li>{0}</li>' -f (ConvertTo-PcInsightDashboardText $x)})
$limits=@(foreach($x in $r.Limitations){'<li>{0}</li>' -f (ConvertTo-PcInsightDashboardText $x)})
$html=@"
<!doctype html>
<html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-src 'none'">
<title>PC Insight | Diagnostico</title>
<style>
:root{color-scheme:dark;--bg:#10151d;--panel:#18212c;--line:#303d4b;--ink:#edf2f8;--muted:#aab9ca;--accent:#63d6cc}*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.5 system-ui,sans-serif}main{max-width:1180px;margin:auto;padding:30px 20px 64px}header{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:16px;border-bottom:1px solid var(--line);padding-bottom:20px}.brand{font-size:25px;letter-spacing:-1px;font-weight:750}.brand span{color:var(--accent)}.eyebrow{font-size:11px;letter-spacing:2px;text-transform:uppercase;color:var(--muted)}h1{font-size:clamp(26px,4vw,42px);letter-spacing:-1.5px;margin:24px 0 4px}h2{font-size:20px;letter-spacing:-.4px;margin:26px 0 12px}h3{font-size:16px;margin:0 0 10px}p{margin:8px 0}.muted,.small{color:var(--muted)}.small{font-size:13px}.pill{display:inline-block;border:1px solid #b88a4e;color:#f1c98b;padding:5px 12px;border-radius:24px;font-size:12px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:12px}.card,.scroll,.notice{background:var(--panel);border:1px solid var(--line);border-radius:12px;padding:18px}.value{font-size:22px;font-weight:650;overflow-wrap:anywhere}.label{font-size:12px;color:var(--muted);text-transform:uppercase;letter-spacing:.7px}.notice{border-left:3px solid #d3a763;margin-top:18px}.capacity-track{height:9px;border-radius:8px;background:#303d4b;overflow:hidden;margin:12px 0}.capacity-fill{height:100%;background:#63d6cc}.capacity-fill.high{background:#e06b6b}.capacity-fill.review{background:#e2b66f}.capacity-fill.neutral{background:#63d6cc}.scroll{overflow-x:auto;padding:0}table{border-collapse:collapse;width:100%;min-width:520px}th,td{text-align:left;vertical-align:top;padding:12px 14px;border-bottom:1px solid var(--line);overflow-wrap:anywhere}th{font-size:12px;color:var(--muted);background:#202c39}tr:last-child td{border-bottom:0}nav{display:flex;gap:16px;flex-wrap:wrap;margin:20px 0}a{color:var(--accent);text-decoration:none}a:hover,a:focus{text-decoration:underline}li{margin:7px 0}footer{border-top:1px solid var(--line);margin-top:32px;padding-top:20px}@media(max-width:580px){main{padding:18px 12px}.card{padding:14px}}
</style></head>
<body><main>
<header><div><div class="brand">PC<span> Insight</span></div><div class="eyebrow">Diagn&oacute;stico local / UX-03</div></div><span class="pill">Experimental &middot; Stress bloqueado</span></header>
<h1>Vis&atilde;o geral da m&aacute;quina</h1><p class="muted">Perfil: $(ConvertTo-PcInsightDashboardText $a.Profile) &middot; $sourceLabel</p>
<p class="small">Inventario: $(ConvertTo-PcInsightDashboardText $r.InventoryCollectedAt) | Telemetria UTC: $(ConvertTo-PcInsightDashboardText $r.Telemetry.StartedAtUtc) | SMART UTC: $(ConvertTo-PcInsightDashboardText $r.SmartStartedAtUtc)</p>
<nav aria-label="Secoes"><a href="#hardware">Hardware</a><a href="#acoes">Alertas</a><a href="#storage">Armazenamento</a><a href="#telemetry">Telemetria</a><a href="#performance">Desempenho</a></nav>
<div class="grid">
<section class="card"><div class="label">Prioridade de manuten&ccedil;&atilde;o</div><div class="value">$(ConvertTo-PcInsightDashboardText $a.ExistingFindingPriority)</div><p class="small">Alertas do invent&aacute;rio; n&atilde;o certificam a sa&uacute;de.</p></section>
<section class="card"><div class="label">Desempenho</div><div class="value">N&atilde;o medido</div><p class="small">Sem pontuacao de benchmark.</p></section>
<section class="card"><div class="label">Adequa&ccedil;&atilde;o ao perfil</div><div class="value">Indeterminada</div><p class="small">Necessita uso representativo.</p></section>
</div>
<h2 id="hardware">Hardware detectado</h2>
<div class="grid">
<section class="card"><div class="label">Processador</div><div class="value">$cpuNames</div><p class="small">$cpuSpec</p></section>
<section class="card"><div class="label">Mem&oacute;ria instalada</div><div class="value">$memory</div><p class="small">Referencia: $(ConvertTo-PcInsightDashboardText $a.MemoryReferenceGiB) GiB. $(Get-PcInsightDashboardLabel $a.MemoryCapacityState).</p></section>
<section class="card"><div class="label">GPU</div><div class="value">$gpuNames</div></section>
<section class="card"><div class="label">Placa-m&atilde;e</div><div class="value">$board</div></section>
</div>
<section class="card" style="margin-top:12px"><h3>Detalhes CPUID</h3><p>Estado: $(Get-PcInsightDashboardLabel $r.Cpuid.Status) | Motivo: $(ConvertTo-PcInsightDashboardText $r.Cpuid.Reason)</p><p>Fabricante: $(ConvertTo-PcInsightDashboardText $r.Cpuid.Vendor) | Fam&iacute;lia/modelo/stepping: $(ConvertTo-PcInsightDashboardText $r.Cpuid.Family) / $(ConvertTo-PcInsightDashboardText $r.Cpuid.Model) / $(ConvertTo-PcInsightDashboardText $r.Cpuid.Stepping)</p><details><summary>Instru&ccedil;&otilde;es e cache observados</summary><pre style="white-space:pre-wrap;overflow-wrap:anywhere">$(ConvertTo-PcInsightDashboardText (ConvertTo-Json -InputObject $r.Cpuid -Depth 8))</pre></details><p class="small">Flags de hardware do processador l&oacute;gico consultado; n&atilde;o comprovam habilita&ccedil;&atilde;o pelo sistema operacional.</p></section>
<h2 id="acoes">Alertas e pr&oacute;ximas a&ccedil;&otilde;es</h2>
<div class="scroll"><table><thead><tr><th>Prioridade</th><th>Componente</th><th>Evidencia original</th><th>Acao</th></tr></thead><tbody>$($findings -join '')</tbody></table></div>
<div class="card" style="margin-top:12px"><h3>Orienta&ccedil;&atilde;o pelo perfil</h3><ul>$($actions -join '')</ul></div>
<h2 id="storage">Armazenamento</h2>
<div class="grid" style="margin-bottom:12px">$($volumeCards -join '')</div>
<div class="scroll"><table><thead><tr><th>Volume</th><th>Capacidade (GiB)</th><th>Livre (%)</th><th>Sistema de arquivos</th></tr></thead><tbody>$($volumes -join '')</tbody></table></div>
<h3 style="margin-top:18px">Discos f&iacute;sicos / Windows</h3><div class="scroll"><table><thead><tr><th>ID local</th><th>Modelo</th><th>Capacidade (GiB)</th><th>Conex&atilde;o</th><th>Estado informado pelo Windows</th><th>Contadores</th></tr></thead><tbody>$($physicalDisks -join '')</tbody></table></div><p class="small">O estado Windows isolado n&atilde;o confirma a sa&uacute;de f&iacute;sica. Sem associa&ccedil;&atilde;o validada entre discos e volumes.</p><h3 style="margin-top:18px">SMART avan&ccedil;ado</h3><p class="small">Provedores opcionais: $(Get-PcInsightDashboardLabel $r.OptionalProvidersState) | SMART: $(Get-PcInsightDashboardLabel $r.SmartState)</p><div class="scroll" style="margin-top:12px"><table><thead><tr><th>Dispositivo SMART</th><th>Modelo</th><th>Estado</th><th>Cobertura</th><th>Temp. (C)</th><th>Horas ligado</th></tr></thead><tbody>$($disks -join '')</tbody></table></div>
<p class="small">$(ConvertTo-PcInsightDashboardText $r.DeviceMapping) SMART PASSED nao certifica saude.</p>
<h2 id="telemetry">Telemetria passiva</h2>
<div class="grid"><section class="card"><div class="label">CPU</div><p>$(Get-PcInsightDashboardLabel $a.CpuPassiveSignal)</p></section><section class="card"><div class="label">RAM</div><p>$(Get-PcInsightDashboardLabel $a.MemoryPassiveSignal)</p></section><section class="card"><div class="label">Sensor CPU</div><p>$(Get-PcInsightDashboardLabel $r.Telemetry.CpuPackageTemperatureStatus)</p></section></div>
<div class="scroll" style="margin-top:12px"><table><thead><tr><th>Metrica</th><th>Estado</th><th>Cobertura</th><th>Min</th><th>Media</th><th>Max</th><th>Unidade</th></tr></thead><tbody>$($metrics -join '')</tbody></table></div>
<h3 style="margin-top:18px">Temperatura AMD ADL</h3><p class="small">Estado da leitura: $(Get-PcInsightDashboardLabel $r.Telemetry.AmdThermal.ReadState) | Motivo: $(ConvertTo-PcInsightDashboardText $r.Telemetry.AmdThermal.Reason)</p>
<div class="scroll"><table><thead><tr><th>Entrada</th><th>Grupo PCI indicativo</th><th>Estado</th><th>Temp. (C)</th></tr></thead><tbody>$($thermal -join '')</tbody></table></div>
<p class="small">Entradas ADL nao equivalem a placas fisicas; amostras curtas nao comprovam adequacao.</p>
<h2 id="performance">Desempenho e upgrades</h2>
<div class="grid">
<section class="card"><h3>CPU / GPU / RAM / Disco</h3><p class="muted">Benchmarks nao executados. Nenhum resultado ou nota inferido.</p></section>
<section class="card"><h3>Upgrade</h3><p class="muted">Nenhuma compra recomendada sem necessidade e compatibilidade comprovadas.</p></section>
</div>
<div class="notice">Modo passivo: este painel nao autoriza cargas, nao altera a maquina e nao inicia processos de benchmark.</div>
<footer><h3>Limites do diagnostico</h3><ul>$($limits -join '')</ul><p class="small">$(ConvertTo-PcInsightDashboardText $a.Limit) Relatorio local; revise antes de compartilhar.</p></footer>
</main></body></html>
"@
$local=[Environment]::GetFolderPath('LocalApplicationData')
if([string]::IsNullOrWhiteSpace($local)){throw 'Local application data unavailable.'}
$folder=Join-Path $local ('PCInsight\Dashboard\'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $folder | Out-Null
$path=Join-Path $folder 'pc-insight.html'
$html | Set-Content -LiteralPath $path -Encoding UTF8
Write-Host "Painel local: $path"
if($Open){Invoke-Item -LiteralPath $path}
if($PassThru){[pscustomobject]@{DashboardPath=$path}}
