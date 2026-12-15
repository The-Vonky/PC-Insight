# Pure preliminary assessment rules. No hardware access or side effects.
function Get-PcInsightFindings {
    param([object]$Inventory, [string]$Profile)
    $findings = New-Object 'System.Collections.Generic.List[object]'
    $ramTargets = @{ Administrativo=8; Contabilidade=16; Desenvolvimento=16; Gaming=16; Edicao=32; IA=32 }
    $target = $ramTargets[$Profile]
    $ram = $Inventory.MemoryGiB
    if ($null -eq $ram -or $ram -le 0) {
        $findings.Add([pscustomobject]@{ Priority='Indeterminado'; Component='RAM'; Evidence='Capacidade indisponivel'; Action='Repetir a coleta; nao recomendar compra.' })
    } elseif ($ram -lt $target) {
        $findings.Add([pscustomobject]@{ Priority='Investigar'; Component='RAM'; Evidence="${ram} GiB detectados; referencia preliminar do perfil: ${target} GiB"; Action='Medir pressao de memoria no uso real e confirmar slots, tipo e capacidade suportada antes de comprar.' })
    }
    if ($Inventory.PhysicalDisks.Status -ne 'OK' -or @($Inventory.PhysicalDisks.Data).Count -eq 0) {
        $findings.Add([pscustomobject]@{ Priority='Indeterminado'; Component='Armazenamento'; Evidence='Estado dos discos fisicos indisponivel'; Action='Consultar SMART/NVMe com ferramenta validada; nao concluir que o disco esta saudavel.' })
    } else {
        foreach ($disk in @($Inventory.PhysicalDisks.Data)) {
            $health = [string]$disk.HealthStatus
            if ($health -match '^(Unhealthy|Warning)$') {
                $findings.Add([pscustomobject]@{ Priority='Urgente'; Component='Armazenamento'; Evidence="Disco $($disk.DeviceId): estado Windows $health"; Action='Verificar backup imediatamente e investigar o disco antes de qualquer benchmark ou stress.' })
            } elseif ($health -ne 'Healthy') {
                $findings.Add([pscustomobject]@{ Priority='Indeterminado'; Component='Armazenamento'; Evidence="Disco $($disk.DeviceId): estado $health"; Action='Consultar SMART/NVMe; estado fisico nao confirmado.' })
            }
            if ($disk.Reliability.Status -ne 'OK' -or $null -eq $disk.Reliability.Data) {
                $findings.Add([pscustomobject]@{ Priority='Indeterminado'; Component='Armazenamento'; Evidence="Disco $($disk.DeviceId): contadores de confiabilidade indisponiveis"; Action='Coletar telemetria com adaptador SMART/NVMe validado.' })
            } else {
                $r=$disk.Reliability.Data
                if (($null -ne $r.ReadErrorsUncorrected -and $r.ReadErrorsUncorrected -gt 0) -or ($null -ne $r.WriteErrorsUncorrected -and $r.WriteErrorsUncorrected -gt 0)) {
                    $findings.Add([pscustomobject]@{ Priority='Alta'; Component='Armazenamento'; Evidence="Disco $($disk.DeviceId): erros nao corrigidos registrados pelo Windows"; Action='Conferir backup e investigar historico e SMART; o contador isolado nao prova falha iminente.' })
                }
            }
        }
    }
    if ($Inventory.Volumes.Status -eq 'OK') {
        foreach ($v in @($Inventory.Volumes.Data)) {
            if ($null -ne $v.FreePercent -and $v.FreePercent -lt 10) {
                $findings.Add([pscustomobject]@{ Priority='Investigar'; Component='Espaco em disco'; Evidence="$($v.Drive): $($v.FreePercent)% livre"; Action='Revisar ocupacao e necessidade de capacidade. Nao apagar arquivos automaticamente.' })
            }
        }
    }
    if ($Inventory.Whea.Status -eq 'OK' -and $Inventory.Whea.Data.Count -gt 0) {
        $findings.Add([pscustomobject]@{ Priority='Investigar'; Component='Estabilidade'; Evidence="$($Inventory.Whea.Data.Count) eventos WHEA nos ultimos 7 dias (limite 200)"; Action='Analisar IDs, contexto e recorrencia; eventos WHEA nao identificam por si so um componente defeituoso.' })
    }
    if ($findings.Count -eq 0) {
        $findings.Add([pscustomobject]@{ Priority='Informativo'; Component='Geral'; Evidence='Nenhum alerta pelas regras preliminares'; Action='Isso nao certifica saude ou adequacao. Benchmarks e testes de estabilidade ainda pendentes.' })
    }
    return $findings.ToArray()
}
