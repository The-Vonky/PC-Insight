# PC Insight 0.1.0 -- read-only Windows pilot, Windows PowerShell 5.1+
[CmdletBinding()]
param(
    [ValidateSet('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA')]
    [string]$Perfil = 'Contabilidade',
    [string]$Saida = (Join-Path $PSScriptRoot 'relatorios')
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Rules.ps1')
if ($env:OS -ne 'Windows_NT') { throw 'Este piloto requer Windows.' }
function Read-Probe([scriptblock]$Operation) {
    try { $data = & $Operation; if ($null -eq $data) { return [pscustomobject]@{Status='Indisponivel';Data=$null} }; [pscustomobject]@{Status='OK';Data=$data} }
    catch { [pscustomobject]@{Status='Indisponivel';Data=$null;ErrorType=$_.Exception.GetType().Name} }
}
function To-GiB($Value) { if ($null -ne $Value -and [double]$Value -gt 0) { [math]::Round([double]$Value / 1GB,2) } }
function Escape-Html($Value) { [System.Net.WebUtility]::HtmlEncode([string]$Value) }
Write-Host 'PC Insight 0.1.0 | Diagnostico preliminar local' -ForegroundColor Cyan
Write-Host 'Nenhum benchmark, stress, instalacao ou alteracao de configuracao sera executado.'
Write-Progress -Activity 'PC Insight' -Status 'Inventario' -PercentComplete 15
$cpu=Read-Probe { Get-CimInstance Win32_Processor -OperationTimeoutSec 15 | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed,L2CacheSize,L3CacheSize }
$system=Read-Probe { Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 15 | Select-Object Manufacturer,Model,TotalPhysicalMemory }
$board=Read-Probe { Get-CimInstance Win32_BaseBoard -OperationTimeoutSec 15 | Select-Object Manufacturer,Product,Version }
$bios=Read-Probe { Get-CimInstance Win32_BIOS -OperationTimeoutSec 15 | Select-Object Manufacturer,SMBIOSBIOSVersion,ReleaseDate }
$os=Read-Probe { Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 15 | Select-Object Caption,Version,BuildNumber,OSArchitecture,LastBootUpTime,FreePhysicalMemory,TotalVisibleMemorySize }
$memory=Read-Probe { Get-CimInstance Win32_PhysicalMemory -OperationTimeoutSec 15 | Select-Object Manufacturer,PartNumber,DeviceLocator,Capacity,Speed,ConfiguredClockSpeed,SMBIOSMemoryType }
$slots=Read-Probe { Get-CimInstance Win32_PhysicalMemoryArray -OperationTimeoutSec 15 | Select-Object MemoryDevices,MaxCapacity,MaxCapacityEx }
$gpu=Read-Probe { Get-CimInstance Win32_VideoController -OperationTimeoutSec 15 | Select-Object Name,DriverVersion,VideoProcessor,CurrentHorizontalResolution,CurrentVerticalResolution }
$battery=Read-Probe { Get-CimInstance Win32_Battery -OperationTimeoutSec 15 | Select-Object Name,BatteryStatus,EstimatedChargeRemaining }
Write-Progress -Activity 'PC Insight' -Status 'Armazenamento' -PercentComplete 55
$disks=Read-Probe {
    foreach ($disk in Get-PhysicalDisk -ErrorAction Stop) {
        $rel=Read-Probe { Get-StorageReliabilityCounter -PhysicalDisk $disk -ErrorAction Stop | Select-Object Temperature,Wear,PowerOnHours,ReadErrorsUncorrected,WriteErrorsUncorrected }
        [pscustomobject]@{ DeviceId=$disk.DeviceId; Model=$disk.FriendlyName; MediaType=[string]$disk.MediaType; BusType=[string]$disk.BusType; SizeGiB=(To-GiB $disk.Size); HealthStatus=[string]$disk.HealthStatus; OperationalStatus=(@($disk.OperationalStatus) -join ', '); Reliability=$rel }
    }
}
$volumes=Read-Probe { Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -OperationTimeoutSec 15 | ForEach-Object { $pct=$null; if ($_.Size -gt 0 -and $null -ne $_.FreeSpace) { $pct=[math]::Round(100.0*$_.FreeSpace/$_.Size,1) }; [pscustomobject]@{Drive=$_.DeviceID;SizeGiB=(To-GiB $_.Size);FreeBytes=$_.FreeSpace;FreePercent=$pct;FileSystem=$_.FileSystem} } }
Write-Progress -Activity 'PC Insight' -Status 'Eventos de estabilidade' -PercentComplete 75
$whea=Read-Probe {
    try { $events=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-WHEA-Logger';StartTime=(Get-Date).AddDays(-7)} -MaxEvents 200 -ErrorAction Stop); [pscustomobject]@{Count=$events.Count;Ids=@($events | Group-Object Id | ForEach-Object { [pscustomobject]@{Id=$_.Name;Count=$_.Count} });Limit=200} }
    catch { if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { [pscustomobject]@{Count=0;Ids=@();Limit=200} } else { throw } }
}
$ram=$null; if ($system.Status -eq 'OK') { $ram=To-GiB $system.Data.TotalPhysicalMemory }
$inventory=[pscustomobject]@{SchemaVersion='0.1.0';CollectedAt=(Get-Date).ToString('o');Profile=$Perfil;MemoryGiB=$ram;CPU=$cpu;System=$system;Motherboard=$board;BIOS=$bios;OS=$os;MemoryModules=$memory;MemoryArrays=$slots;GPU=$gpu;Battery=$battery;PhysicalDisks=$disks;Volumes=$volumes;Whea=$whea;Benchmarks='Nao executados';StressTests='Nao executados';SensorCoverage='Nao avaliada'}
$findings=@(Get-PcInsightFindings -Inventory $inventory -Profile $Perfil)
$report=[pscustomobject]@{Inventory=$inventory;Findings=$findings;Limitations=@('Coleta preliminar; nao certifica saude ou estabilidade.','Referencias de RAM nao sao requisitos oficiais nem indicacao automatica de compra.','Sem benchmark, stress, sensores completos, VRAM precisa, SMART bruto ou analise de compatibilidade.','Campos indisponiveis e nulos nao significam ausencia de falha.')}
Write-Progress -Activity 'PC Insight' -Status 'Gerando relatorio' -PercentComplete 90
$folder=Join-Path $Saida ((Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$json=Join-Path $folder 'diagnostico.json'; $html=Join-Path $folder 'diagnostico.html'
$report | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $json -Encoding UTF8
$sections=New-Object 'System.Collections.Generic.List[string]'
foreach ($property in $inventory.PSObject.Properties) {
    $value=$property.Value
    $raw=if ($null -eq $value) {'Indisponivel'} else { $value | ConvertTo-Json -Depth 10 }
    $sections.Add(('<details><summary>{0}</summary><pre>{1}</pre></details>' -f (Escape-Html $property.Name),(Escape-Html $raw)))
}
$rows=foreach($f in $findings){ '<tr><td>{0}</td><td>{1}</td><td>{2}</td><td>{3}</td></tr>' -f (Escape-Html $f.Priority),(Escape-Html $f.Component),(Escape-Html $f.Evidence),(Escape-Html $f.Action) }
$profileHtml=Escape-Html $Perfil; $ramHtml=if ($null -eq $ram) {'N/D'} else {"$ram GiB"}; $stamp=Escape-Html $inventory.CollectedAt
$page=@"
<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>PC Insight</title><style>
*{box-sizing:border-box}body{background:#0d1522;color:#e3ebf7;font:16px system-ui;margin:0}main{max-width:1050px;margin:auto;padding:36px 20px}h1{font-size:44px;margin:0}h2{margin-top:32px}p{color:#b7c5d9;line-height:1.6}.eyebrow{letter-spacing:.15em;color:#62d6b3;font-size:12px}.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:12px}.card,details{background:#172334;border:1px solid #293c53;border-radius:12px;padding:16px}.card strong{display:block;font-size:24px;margin-top:8px}.card span{color:#9fb3c9;font-size:13px}table{width:100%;border-collapse:collapse;background:#172334}td,th{padding:12px;border-bottom:1px solid #293c53;text-align:left;vertical-align:top}th{color:#62d6b3}details{margin:8px 0}summary{cursor:pointer}pre{white-space:pre-wrap;overflow-wrap:anywhere;color:#c0cde0}.scroll{overflow:auto}.notice{border-left:3px solid #f0bb6a;padding-left:16px}@media print{body{background:white;color:black}p,.card span,pre{color:#333}.card,details,table{background:white;color:black}}
</style></head><body><main><div class="eyebrow">PC INSIGHT / PILOTO 0.1.0</div><h1>Raio X do computador</h1><p>$stamp &middot; Diagnostico local preliminar</p><div class="cards"><div class="card"><span>Perfil</span><strong>$profileHtml</strong></div><div class="card"><span>Memoria detectada</span><strong>$ramHtml</strong></div><div class="card"><span>Teste de estresse</span><strong>Nao executado</strong></div><div class="card"><span>Pontuacao</span><strong>Nao calibrada</strong></div></div><h2>Recomendacoes preliminares</h2><p class="notice">Nenhuma recomendacao equivale a certificacao de saude. Referencias de RAM sao hipoteses para investigacao, nao ordens de compra. Sem benchmark, SMART bruto, sensores completos ou teste de estabilidade.</p><div class="scroll"><table><thead><tr><th>Prioridade</th><th>Componente</th><th>Evidencia</th><th>Acao sugerida</th></tr></thead><tbody>$($rows -join "`n")</tbody></table></div><h2>Evidencias tecnicas</h2>$($sections -join "`n")<p>Dados indisponiveis nao significam ausencia de defeitos. O relatorio permanece local.</p></main></body></html>
"@
$page | Set-Content -LiteralPath $html -Encoding UTF8
Write-Progress -Activity 'PC Insight' -Completed
Write-Host "Relatorio HTML: $html" -ForegroundColor Green
Write-Host "Dados JSON: $json"
Write-Host 'Abra o HTML no navegador. Revise os dados antes de compartilhar.'
