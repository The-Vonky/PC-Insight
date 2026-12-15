# PC-01F: interpret smartctl JSON. No hardware access or external commands.
function ConvertTo-PcInsightSmartSummary {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)][object]$Report)
    $exit=$Report.smartctl.exit_status
    if (($exit -isnot [int] -and $exit -isnot [long]) -or $exit -lt 0 -or $exit -gt 255) { throw 'Invalid smartctl exit status.' }
    $exit=[int]$exit
    $passed=$Report.smart_status.passed
    $deviceVerdict='Indisponivel'
    if ($passed -is [bool]) {
        if ($passed) { $deviceVerdict='PASSED' } else { $deviceVerdict='FAILED' }
    }
    $limitedAccess=$false
    foreach ($m in @($Report.smartctl.messages)) {
        if ($m.string -is [string] -and $m.string -match 'Limited functionality due to missing admin rights') { $limitedAccess=$true }
    }
    $nv=$Report.nvme_smart_health_information_log
    $readIncomplete=($exit -band 7) -ne 0
    $critical=($exit -band 8) -ne 0 -or ($passed -is [bool] -and -not $passed)
    $warning=($exit -band 240) -ne 0
    $nvCritical=$null
    if ($null -ne $nv -and ($nv.critical_warning -is [int] -or $nv.critical_warning -is [long]) -and $nv.critical_warning -ge 0 -and $nv.critical_warning -le 255) {
        $nvCritical=$nv.critical_warning
        if ($nvCritical -ne 0) { $warning=$true }
    }
    $state='Indeterminado'
    if ($critical) { $state='Alerta SMART' }
    elseif ($warning) { $state='Investigar' }
    elseif (-not $readIncomplete -and $passed -is [bool] -and $passed) { $state='SMART aprovado pelo dispositivo' }
    $metrics=[ordered]@{}
    foreach ($pair in @(
        @{Key='TemperaturaC';Value=$Report.temperature.current},
        @{Key='HorasLigado';Value=$Report.power_on_time.hours},
        @{Key='NVMeDesgastePercentual';Value=$nv.percentage_used},
        @{Key='NVMeReservaPercentual';Value=$nv.available_spare},
        @{Key='NVMeErrosDeMidia';Value=$nv.media_errors},
        @{Key='NVMeDesligamentosInseguros';Value=$nv.unsafe_shutdowns},
        @{Key='NVMeAlertaBits';Value=$nvCritical}
    )) {
        $v=$pair.Value
        if ($v -is [int] -or $v -is [long] -or $v -is [decimal] -or $v -is [double]) {
            if (-not [double]::IsNaN([double]$v) -and -not [double]::IsInfinity([double]$v)) {
                if ($pair.Key -eq 'TemperaturaC' -or $v -ge 0) { $metrics[$pair.Key]=$v }
            }
        }
    }
    [pscustomobject]@{
        Fonte='smartctl'
        Estado=$state
        ResultadoDispositivo=$deviceVerdict
        AcessoLimitadoDetectado=$limitedAccess
        LeituraIncompleta=$readIncomplete
        ExitStatus=$exit
        Metricas=[pscustomobject]$metrics
        Limite='Resultado informado pelo dispositivo; nao certifica saude ou vida util.'
    }
}
