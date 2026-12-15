# PC-01H: combine saved inventory and current read-only SMART results locally.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ReportPath,
    [Parameter(Mandatory=$true)][ValidatePattern('^/dev/sd[a-z]$')][string[]]$Device,
    [string]$SmartctlPath=(Join-Path $env:ProgramFiles 'smartmontools\bin\smartctl.exe'),
    [string]$CpuidPath,
    [switch]$IncludeTelemetry,
    [switch]$IncludeAmdThermal
)
$ErrorActionPreference='Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
$review=& (Join-Path $PSScriptRoot '..\pc-01e\Review-Local.ps1') -ReportPath $ReportPath -AsObject
if ($null -eq $review.Inventory) { throw 'Inventory review failed.' }
$smartStarted=[DateTime]::UtcNow.ToString('o')
$smart=@(& (Join-Path $PSScriptRoot '..\pc-01g\Read-SmartAta.ps1') -Device $Device -SmartctlPath $SmartctlPath)
foreach ($d in ($Device | Select-Object -Unique)) {
    if (@($smart | Where-Object Device -eq $d).Count -eq 0) {
        $smart+= [pscustomobject]@{Device=$d;Estado='Indeterminado';Reason='not_collected'}
    }
}
$cpuid=[pscustomobject]@{Status='NotRequested'}
if (-not [string]::IsNullOrWhiteSpace($CpuidPath)) {
    $cpuid=& (Join-Path $PSScriptRoot '..\pc-01k\Read-Cpuid.ps1') -ExecutablePath $CpuidPath
}
$telemetry=[pscustomobject]@{Mode='NotRequested';StressGate='BLOCKED'}
if ($IncludeTelemetry -or $IncludeAmdThermal) {
    try {
        $telemetry=& (Join-Path $PSScriptRoot '..\telemetry-02\Collect-Passive.ps1') -IncludeAmdThermal:$IncludeAmdThermal
    } catch {
        $telemetry=[pscustomobject]@{Mode='Unavailable';Reason='InvocationFailed';StressGate='BLOCKED'}
    }
}
$combined=[pscustomobject]@{
    SchemaVersion='0.1.0-experimental-combined'
    InventoryCollectedAt=$review.Inventory.CollectedAt
    SmartStartedAtUtc=$smartStarted
    GeneratedAtUtc=[DateTime]::UtcNow.ToString('o')
    Inventory=$review.Inventory
    MemoryModulesGiB=$review.MemoryModulesGiB
    Findings=@($review.Findings)
    Smart=$smart
    Cpuid=$cpuid
    Telemetry=$telemetry
    DeviceMapping='Nao validado; nao associar /dev/sdX a discos Windows ou volumes por ordem ou modelo.'
    Limitations=@('Inventario anterior e SMART atual podem ter timestamps distintos; confirmar mesma maquina e configuracao.','Resultado PASSED nao certifica saude. Atributos ATA brutos dependem do fabricante.','Contadores CIM e SMART sao fontes distintas; alertas CIM nao foram removidos.','Sem benchmark, stress ou recomendacao de compra definitiva.','CPUID: apenas processador logico consultado; flags de hardware nao confirmam habilitacao pelo SO.')
}
function ConvertTo-PcInsightHtmlText($v) {
    if ($null -eq $v) { return 'N/D' }
    return [System.Net.WebUtility]::HtmlEncode([string]$v)
}
$rows=foreach($f in $combined.Findings) {
    '<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td></tr>' -f (ConvertTo-PcInsightHtmlText $f.Priority),(ConvertTo-PcInsightHtmlText $f.Component),(ConvertTo-PcInsightHtmlText $f.Evidence),(ConvertTo-PcInsightHtmlText $f.Action)
}
$diskCards=foreach($d in $smart) {
    $state=$d.Estado
    if ($null -ne $d.Summary) { $state=$d.Summary.Estado }
    $coverage=if($null -eq $d.Summary){'Indisponivel'}elseif($d.Summary.LeituraIncompleta){'Parcial'}else{'Sem erro de leitura sinalizado'}
    $attrs=ConvertTo-PcInsightHtmlText (ConvertTo-Json -InputObject @($d.AtaRawAttributes) -Depth 5)
    '<section class="disk"><h3>{0}</h3><p>{1}</p><dl><dt>Resultado SMART</dt><dd>{2}</dd><dt>Estado</dt><dd>{3}</dd><dt>Cobertura</dt><dd>{4}</dd><dt>Temperatura (C)</dt><dd>{5}</dd><dt>Horas ligado</dt><dd>{6}</dd><dt>Capacidade (GiB)</dt><dd>{7}</dd><dt>Atributo Kingston 231 (bruto)</dt><dd>{8}</dd><dt>Evidencia de acesso</dt><dd>{9}</dd><dt>Sessao elevada</dt><dd>{10}</dd><dt>Erro de coleta</dt><dd>{11}</dd></dl><details><summary>Atributos ATA brutos</summary><pre>{12}</pre></details></section>' -f (ConvertTo-PcInsightHtmlText $d.Device),(ConvertTo-PcInsightHtmlText $d.ModelIdentificado),(ConvertTo-PcInsightHtmlText $d.Summary.ResultadoDispositivo),(ConvertTo-PcInsightHtmlText $state),(ConvertTo-PcInsightHtmlText $coverage),(ConvertTo-PcInsightHtmlText $d.Summary.Metricas.TemperaturaC),(ConvertTo-PcInsightHtmlText $d.Summary.Metricas.HorasLigado),(ConvertTo-PcInsightHtmlText $d.CapacityGiB),(ConvertTo-PcInsightHtmlText $d.KingstonLifeLeftRaw),(ConvertTo-PcInsightHtmlText $d.Summary.EvidenciaDeAcesso),(ConvertTo-PcInsightHtmlText $d.Summary.SessaoElevada),(ConvertTo-PcInsightHtmlText $d.Reason),$attrs
}
$cpuDetails=ConvertTo-PcInsightHtmlText (ConvertTo-Json -InputObject $cpuid -Depth 8)
$cpuCards='<section class="disk"><h3>{0}</h3><dl><dt>Estado da coleta</dt><dd>{1}</dd><dt>Fabricante</dt><dd>{2}</dd><dt>Familia / modelo / stepping</dt><dd>{3} / {4} / {5}</dd><dt>Motivo se indisponivel</dt><dd>{6}</dd></dl><details><summary>Cache, instrucoes e proveniencia</summary><pre>{7}</pre></details></section>' -f (ConvertTo-PcInsightHtmlText $cpuid.Brand),(ConvertTo-PcInsightHtmlText $cpuid.Status),(ConvertTo-PcInsightHtmlText $cpuid.Vendor),(ConvertTo-PcInsightHtmlText $cpuid.Family),(ConvertTo-PcInsightHtmlText $cpuid.Model),(ConvertTo-PcInsightHtmlText $cpuid.Stepping),(ConvertTo-PcInsightHtmlText $cpuid.Reason),$cpuDetails
$telemetryRows=foreach ($m in $telemetry.Summary.PSObject.Properties) {
    $v=$m.Value
    '<tr><td>{0}</td><td>{1}</td><td>{2}/{3}</td><td>{4}</td><td>{5}</td><td>{6}</td><td>{7}</td></tr>' -f (ConvertTo-PcInsightHtmlText $m.Name),(ConvertTo-PcInsightHtmlText $v.Status),(ConvertTo-PcInsightHtmlText $v.Reported),(ConvertTo-PcInsightHtmlText $v.Total),(ConvertTo-PcInsightHtmlText $v.Minimum),(ConvertTo-PcInsightHtmlText $v.Mean),(ConvertTo-PcInsightHtmlText $v.Maximum),(ConvertTo-PcInsightHtmlText $v.Unit)
}
$thermalRows=foreach ($t in $telemetry.AmdThermal.Readings) {
    '<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td></tr>' -f (ConvertTo-PcInsightHtmlText $t.Ordinal),(ConvertTo-PcInsightHtmlText $t.PciGroupHint),(ConvertTo-PcInsightHtmlText $t.Status),(ConvertTo-PcInsightHtmlText $t.TemperatureC)
}
$telemetryHtml=@"
<h2>Telemetria passiva</h2><p>Modo: $(ConvertTo-PcInsightHtmlText $telemetry.Mode) | Inicio UTC: $(ConvertTo-PcInsightHtmlText $telemetry.StartedAtUtc) | Fim UTC: $(ConvertTo-PcInsightHtmlText $telemetry.FinishedAtUtc)</p><div class="scroll"><table><thead><tr><th>Metrica</th><th>Estado</th><th>Cobertura</th><th>Min</th><th>Media</th><th>Max</th><th>Unidade</th></tr></thead><tbody>$($telemetryRows -join [Environment]::NewLine)</tbody></table></div><h3>Temperatura AMD ADL</h3><p>Leitura: $(ConvertTo-PcInsightHtmlText $telemetry.AmdThermal.ReadState). Grupo PCI e apenas uma indicacao local; entradas nao equivalem a placas fisicas.</p><div class="scroll"><table><thead><tr><th>Entrada</th><th>Grupo PCI</th><th>Estado</th><th>Temperatura (C)</th></tr></thead><tbody>$($thermalRows -join [Environment]::NewLine)</tbody></table></div><p>Temperatura CPU: $(ConvertTo-PcInsightHtmlText $telemetry.CpuPackageTemperatureStatus) | Stress: $(ConvertTo-PcInsightHtmlText $telemetry.StressGate)</p><p>$(ConvertTo-PcInsightHtmlText $telemetry.Limit)</p>
"@
$inventoryDetails=foreach($p in $review.Inventory.PSObject.Properties) {
    '<details><summary>{0}</summary><pre>{1}</pre></details>' -f (ConvertTo-PcInsightHtmlText $p.Name),(ConvertTo-PcInsightHtmlText (ConvertTo-Json -InputObject $p.Value -Depth 12))
}
$limits=foreach($l in $combined.Limitations){'<li>{0}</li>' -f (ConvertTo-PcInsightHtmlText $l)}
$html=@"
<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>PC Insight | Diagnostico integrado</title><style>body{margin:0;background:#101827;color:#e5edf8;font:16px system-ui}main{max-width:1100px;margin:auto;padding:32px 18px}h1{font-size:34px}h2{margin-top:28px}p,dt{color:#a8b9ce}dd{margin:0;font-weight:600}dl{display:grid;grid-template-columns:1fr 1fr;gap:8px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:12px}.disk,details{padding:16px;border:1px solid #30435a;border-radius:12px;background:#182538;margin:8px 0}pre{white-space:pre-wrap;overflow-wrap:anywhere}table{border-collapse:collapse;width:100%}td,th{padding:10px;text-align:left;border-bottom:1px solid #344358;vertical-align:top}.scroll{overflow:auto}.warn{border-left:3px solid #eab76b;padding-left:14px}</style></head><body><main><p>PC INSIGHT / PC-01H / EXPERIMENTAL</p><h1>Diagnostico integrado</h1><p>Perfil: $(ConvertTo-PcInsightHtmlText $review.Inventory.Profile) | RAM dos modulos: $(ConvertTo-PcInsightHtmlText $review.MemoryModulesGiB) GiB</p><p>Inventario: $(ConvertTo-PcInsightHtmlText $combined.InventoryCollectedAt) | SMART UTC: $(ConvertTo-PcInsightHtmlText $smartStarted)</p><p class="warn">$(ConvertTo-PcInsightHtmlText $combined.DeviceMapping)</p><h2>Recomendacoes preliminares</h2><div class="scroll"><table><thead><tr><th>Prioridade</th><th>Componente</th><th>Evidencia</th><th>Acao</th></tr></thead><tbody>$($rows -join [Environment]::NewLine)</tbody></table></div><h2>Armazenamento / SMART</h2><div class="grid">$($diskCards -join [Environment]::NewLine)</div><h2>Processador / CPUID</h2>$cpuCards$telemetryHtml<h2>Inventario Windows</h2>$($inventoryDetails -join [Environment]::NewLine)<h2>Limites</h2><ul>$($limits -join [Environment]::NewLine)</ul></main></body></html>
"@
$local=[Environment]::GetFolderPath('LocalApplicationData')
if ([string]::IsNullOrWhiteSpace($local)) { throw 'Local application data unavailable.' }
$folder=Join-Path $local ('PCInsight\Combined\'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $folder | Out-Null
$jsonPath=Join-Path $folder 'diagnostico-integrado.json'
$htmlPath=Join-Path $folder 'diagnostico-integrado.html'
$combined | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $jsonPath -Encoding UTF8
$html | Set-Content -LiteralPath $htmlPath -Encoding UTF8
Write-Host "Relatorio HTML: $htmlPath"
Write-Host "Relatorio JSON: $jsonPath"
Write-Host 'Relatorios locais; revise antes de compartilhar. Diagnostico nao conclusivo.'
