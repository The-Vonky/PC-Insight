$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Smart-Rules.ps1')
$cases=@(
    @{Json='{"smartctl":{"exit_status":0},"smart_status":{"passed":true}}';Expected='SMART aprovado pelo dispositivo';Partial=$false},
    @{Json='{"smartctl":{"exit_status":0}}';Expected='Indeterminado';Partial=$false},
    @{Json='{"smartctl":{"exit_status":2}}';Expected='Indeterminado';Partial=$true},
    @{Json='{"smartctl":{"exit_status":4},"smart_status":{"passed":true}}';Expected='Indeterminado';Partial=$true},
    @{Json='{"smartctl":{"exit_status":8},"smart_status":{"passed":false}}';Expected='Alerta SMART';Partial=$false},
    @{Json='{"smartctl":{"exit_status":12},"smart_status":{"passed":false}}';Expected='Alerta SMART';Partial=$true},
    @{Json='{"smartctl":{"exit_status":16},"smart_status":{"passed":true}}';Expected='Investigar';Partial=$false},
    @{Json='{"smartctl":{"exit_status":64}}';Expected='Investigar';Partial=$false},
    @{Json='{"smartctl":{"exit_status":0},"smart_status":{"passed":true},"nvme_smart_health_information_log":{"critical_warning":4,"percentage_used":105,"media_errors":2}}';Expected='Investigar';Partial=$false},
    @{Json='{"smartctl":{"exit_status":0},"smart_status":{"passed":"true"}}';Expected='Indeterminado';Partial=$false}
)
foreach ($case in $cases) {
    $r=ConvertTo-PcInsightSmartSummary (ConvertFrom-Json $case.Json)
    if ($r.Estado -ne $case.Expected -or $r.LeituraIncompleta -ne $case.Partial) { throw "Unexpected SMART result: $($case.Json)" }
}
$private=ConvertTo-PcInsightSmartSummary (ConvertFrom-Json '{"smartctl":{"exit_status":0},"serial_number":"PRIVATE123","nvme_smart_health_information_log":{"percentage_used":105,"media_errors":0}}')
if (($private | ConvertTo-Json -Depth 5) -match 'PRIVATE123' -or $private.Metricas.NVMeDesgastePercentual -ne 105 -or $private.Metricas.NVMeErrosDeMidia -ne 0) { throw 'Privacy or metrics regression.' }
$partial=ConvertTo-PcInsightSmartSummary (ConvertFrom-Json '{"smartctl":{"exit_status":4,"messages":[{"string":"Warning: Limited functionality due to missing admin rights","severity":"warning"}]},"smart_status":{"passed":true}}')
if ($partial.ResultadoDispositivo -ne 'PASSED' -or $partial.Estado -ne 'Indeterminado' -or -not $partial.LeituraIncompleta -or -not $partial.AcessoLimitadoDetectado) { throw 'Partial verdict regression.' }
$failed=ConvertTo-PcInsightSmartSummary (ConvertFrom-Json '{"smartctl":{"exit_status":12},"smart_status":{"passed":false}}')
if ($failed.ResultadoDispositivo -ne 'FAILED' -or $failed.Estado -ne 'Alerta SMART' -or -not $failed.LeituraIncompleta -or $failed.AcessoLimitadoDetectado) { throw 'Failed verdict regression.' }
$unknown=ConvertTo-PcInsightSmartSummary (ConvertFrom-Json '{"smartctl":{"exit_status":0},"smart_status":{"passed":"true"}}')
if ($unknown.ResultadoDispositivo -ne 'Indisponivel' -or $unknown.AcessoLimitadoDetectado) { throw 'Unknown verdict regression.' }
Write-Host '14 SMART synthetic cases passed.'
