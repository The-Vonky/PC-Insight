# Pure preliminary capacity and passive evidence assessment.
function Test-PcInsightAssessmentNumber($Value,[double]$Min,[double]$Max) {
    if($null -eq $Value -or $Value -is [string] -or $Value -is [bool] -or $Value -isnot [ValueType]){return $false}
    try{$v=[double]$Value}catch{return $false}
    return (-not [double]::IsNaN($v) -and -not [double]::IsInfinity($v) -and $v -ge $Min -and $v -le $Max)
}
function Get-PcInsightProfileAssessment {
    param([object]$Combined,[string]$Profile)
    $targets=@{Administrativo=8;Contabilidade=16;Desenvolvimento=16;Gaming=16;Edicao=32;IA=32}
    if(-not $targets.ContainsKey($Profile)){throw 'Unsupported profile.'}
    $ram=$Combined.MemoryModulesGiB
    $reference=$targets[$Profile]
    $capacity='Unknown'
    if(Test-PcInsightAssessmentNumber $ram 0.125 1048576){
        $capacity=if($ram -lt $reference){'BelowHeuristicReference'}else{'MeetsHeuristicReference'}
    }
    $findings=@($Combined.Findings | Where-Object {$null -ne $_})
    $priority=if(@($findings | Where-Object {$_.Priority -eq 'Urgente'}).Count -gt 0){'Urgente'}elseif(@($findings | Where-Object {$_.Priority -eq 'Alta'}).Count -gt 0){'Alta'}elseif(@($findings | Where-Object {$_.Priority -eq 'Investigar'}).Count -gt 0){'Investigar'}else{'Indeterminado'}
    $cpu=$Combined.Telemetry.Summary.CpuUsage
    $mem=$Combined.Telemetry.Summary.AvailableMemory
    $cpuSignal='Unknown'
    $ramSignal='Unknown'
    # Short passive samples, not representative workload tests.
    if($cpu.Status -eq 'Reported' -and $cpu.Unit -eq 'percent' -and $cpu.Total -eq 5 -and $cpu.Reported -eq 5 -and (Test-PcInsightAssessmentNumber $cpu.Mean 0 100)){
        $cpuSignal=if($cpu.Mean -ge 85){'HighObservedUsage'}else{'HighMeanNotObserved'}
    }
    if($mem.Status -eq 'Reported' -and $mem.Unit -eq 'MiB' -and $mem.Total -eq 5 -and $mem.Reported -eq 5 -and (Test-PcInsightAssessmentNumber $mem.Minimum 0 1073741824)){
        $ramSignal=if($mem.Minimum -lt 1024){'LowAvailableMemoryObserved'}else{'LowAvailableMemoryNotObserved'}
    }
    $next=@()
    if($priority -in @('Urgente','Alta')){$next+='Investigar alertas prioritarios do relatorio original antes de testar carga.'}
    if($capacity -eq 'BelowHeuristicReference' -or $ramSignal -eq 'LowAvailableMemoryObserved'){$next+='Medir uso representativo e confirmar compatibilidade de RAM antes de recomendar compra.'}
    if($cpuSignal -eq 'HighObservedUsage'){$next+='Medir uso sustentado de CPU durante tarefas representativas.'}
    $next+='Confirmar configuracao atual, tarefas reais, metas de resposta e compatibilidade antes de recomendar upgrade.'
    [pscustomobject]@{
        SchemaVersion='0.1.0-experimental';Profile=$Profile;ReferencePolicy='HeuristicV1-Uncalibrated'
        MemoryReferenceGiB=$reference;InstalledModuleGiB=$ram;MemoryCapacityState=$capacity
        ExistingFindingPriority=$priority;CpuPassiveSignal=$cpuSignal;MemoryPassiveSignal=$ramSignal
        AdequacyStatus='Indeterminate';PerformanceScore=$null;UpgradeRecommendation=$null
        NextActions=$next;StressAuthorization='BLOCKED'
        Limit='Heuristic references and short historical samples only; no representative workload, validated compatibility or benchmark.'
    }
}
function Get-PcInsightMemoryTestPlan {
    param([object]$AvailableMiB)
    # Planning only: conservative prototype ceiling, not a validated allocation guarantee.
    $r=[ordered]@{Status='Unavailable';Reason='InvalidAvailableMemory';AvailableMiB=$AvailableMiB;WorkingSetMiB=$null;BudgetMiB=$null;Threads=1;StressAuthorization='BLOCKED'}
    if(-not (Test-PcInsightAssessmentNumber $AvailableMiB 0 1073741824)){return [pscustomobject]$r}
    if($AvailableMiB -lt 2176){$r.Reason='InsufficientHeadroom';return [pscustomobject]$r}
    $budget=[math]::Floor([math]::Min(128,[math]::Min($AvailableMiB/16,$AvailableMiB-2048)))
    if($budget -lt 16){$r.Reason='InsufficientHeadroom';return [pscustomobject]$r}
    $r.Status='ProposedOnly';$r.Reason=$null;$r.BudgetMiB=$budget
    $r.WorkingSetMiB=[math]::Floor($budget/2)
    [pscustomobject]$r
}
