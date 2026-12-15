# PC-01E: re-evaluate a saved v0.1.0 report, without accessing hardware or changing files.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ReportPath,[switch]$AsObject)
$ErrorActionPreference='Stop'
$root=Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
. (Join-Path $root 'prototype\v0.1.0\Rules.ps1')
. (Join-Path $PSScriptRoot 'Space-Rules.ps1')
$file=Get-Item -LiteralPath $ReportPath
if ($file.PSIsContainer -or $file.Length -le 0 -or $file.Length -gt 20MB) { throw 'Invalid report file.' }
$r=Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
$i=$r.Inventory
if ($null -eq $i -or $i.SchemaVersion -ne '0.1.0' -or $i.Profile -notin @('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA')) { throw 'Unsupported report.' }
# Sum reported physical module capacities, only if every returned module has valid capacity.
$installed=$null
if ($i.MemoryModules.Status -eq 'OK' -and $null -ne $i.MemoryModules.Data) {
    $modules=@($i.MemoryModules.Data)
    $valid=$modules.Count -gt 0
    $bytes=[decimal]0
    foreach ($m in $modules) {
        $capacity=[decimal]0
        if ($null -eq $m -or -not [decimal]::TryParse([string]$m.Capacity,[ref]$capacity) -or $capacity -le 0 -or $capacity -ne [decimal]::Truncate($capacity)) { $valid=$false; break }
        $bytes+=$capacity
    }
    if ($valid) { $installed=$bytes / 1GB }
}
$adjusted=$i.PSObject.Copy()
$adjusted.MemoryGiB=$installed
# Reuse original disk health and WHEA rules. Recompute space flags separately.
$findings=@(Get-PcInsightFindings -Inventory $adjusted -Profile $i.Profile | Where-Object { $_.Component -notin @('Espaco em disco','Geral') })
foreach ($f in $findings) {
    if ($f.Component -eq 'RAM') {
        if ($null -eq $installed) { $f.Evidence='Capacidade dos modulos fisicos nao confirmada' }
        else { $f.Evidence="Modulos fisicos: $installed GiB; $($f.Evidence)" }
    }
}
if ($i.Volumes.Status -eq 'OK') {
    foreach ($v in @($i.Volumes.Data)) {
        $pct=Get-PcInsightFreePercent $v.FreePercent
        $priority=Get-PcInsightSpacePriority $v.FreePercent
        $drive=([string]$v.Drive).TrimEnd(':')
        if ($priority -eq 'Indeterminado') {
            $findings+= [pscustomobject]@{Priority='Indeterminado';Component='Espaco em disco';Evidence="Volume ${drive}: espaco livre nao confirmado";Action='Repetir a coleta.'}
        } elseif ($priority -ne 'Sem alerta') {
            $findings+= [pscustomobject]@{Priority=$priority;Component='Espaco em disco';Evidence="Volume ${drive}: $pct% livre";Action='Revisar ocupacao e capacidade com autorizacao do TI. Nao apagar arquivos automaticamente.'}
        }
    }
} else {
    $findings+= [pscustomobject]@{Priority='Indeterminado';Component='Espaco em disco';Evidence='Volumes indisponiveis';Action='Repetir a coleta.'}
}
$orderedFindings=@($findings | Sort-Object @{Expression={switch($_.Priority){'Urgente'{0};'Alta'{1};'Investigar'{2};default{3}}}})
if ($AsObject) {
    [pscustomobject]@{Inventory=$i;MemoryModulesGiB=$installed;Findings=$orderedFindings}
    return
}
Write-Host "RAM informada pelo sistema (GiB): $($i.MemoryGiB)"
Write-Host "RAM dos modulos retornados (GiB): $(if($null -eq $installed){'Indisponivel'}else{$installed})"
Write-Host "Bateria: $($i.Battery.Status) (ausencia pode ser normal em desktop; tipo nao inferido)"
$orderedFindings | Format-Table Priority,Component,Evidence,Action -Wrap -AutoSize
if ($findings.Count -eq 0) { Write-Host 'Nenhum alerta pelas regras atuais; nao certifica saude.' }
Write-Host 'Revisao offline; limites de RAM e espaco sao heuristicas, nao medicao de desempenho.'
