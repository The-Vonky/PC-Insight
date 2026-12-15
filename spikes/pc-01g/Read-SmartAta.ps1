# PC-01G: bounded, read-only smartctl spike for explicitly selected ATA devices.
[CmdletBinding()]
param(
    [string]$SmartctlPath=(Join-Path $env:ProgramFiles 'smartmontools\bin\smartctl.exe'),
    [Parameter(Mandatory=$true)][ValidatePattern('^/dev/sd[a-z]$')][string[]]$Device
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\pc-01f\Smart-Rules.ps1')
if ($env:OS -ne 'Windows_NT') { throw 'Windows required.' }
$exe=Get-Item -LiteralPath $SmartctlPath
if ($exe.PSIsContainer -or $exe.Name -ine 'smartctl.exe') { throw 'Invalid smartctl path.' }
if ($Device.Count -lt 1 -or $Device.Count -gt 8) { throw 'Select 1 to 8 known ATA devices.' }
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$principal=New-Object Security.Principal.WindowsPrincipal($identity)
$sessionElevated=$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$identity.Dispose()
foreach ($disk in ($Device | Select-Object -Unique)) {
    $p=New-Object System.Diagnostics.Process
    $p.StartInfo.FileName=$exe.FullName
    $p.StartInfo.Arguments="-j -q noserial -a -d ata $disk"
    $p.StartInfo.UseShellExecute=$false
    $p.StartInfo.RedirectStandardOutput=$true
    $p.StartInfo.RedirectStandardError=$true
    $p.StartInfo.CreateNoWindow=$true
    try {
        if (-not $p.Start()) { throw 'start_failed' }
        $out=$p.StandardOutput.ReadToEndAsync()
        $err=$p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit(30000)) {
            try { if (-not $p.HasExited) { $p.Kill() } } catch {}
            if (-not $p.WaitForExit(5000)) { throw 'timeout_exit_unconfirmed' }
            throw 'timeout'
        }
        if (-not $out.Wait(3000) -or -not $err.Wait(3000)) { throw 'output_timeout' }
        $raw=$out.Result
        if ([string]::IsNullOrWhiteSpace($raw) -or $raw.Length -gt 2000000) { throw 'invalid_output_size' }
        $report=ConvertFrom-Json -InputObject $raw
        if ($report.smartctl.exit_status -ne $p.ExitCode) { throw 'exit_status_mismatch' }
        if ($report.smartctl.version[0] -ne 7 -or $report.smartctl.version[1] -ne 5) { throw 'unvalidated_version' }
        $summary=ConvertTo-PcInsightSmartSummary -Report $report
        if ($err.Result -match 'Limited functionality due to missing admin rights') { $summary.AcessoLimitadoDetectado=$true }
        $access='Aviso nao detectado; permissao de comandos nao confirmada'
        if ($summary.AcessoLimitadoDetectado) { $access='Aviso de falta de privilegios detectado' }
        $summary | Add-Member -NotePropertyName SessaoElevada -NotePropertyValue $sessionElevated
        $summary | Add-Member -NotePropertyName EvidenciaDeAcesso -NotePropertyValue $access
        # ATA raw attributes are vendor-specific: retain selected numeric values as evidence, never a health percentage.
        $attrs=@(foreach ($a in $report.ata_smart_attributes.table) {
            if ($null -ne $a -and $a.id -in @(5,12,169,172,181,182,187,192,196,197,198,199,218,231,233,241,242) -and ($a.raw.value -is [int] -or $a.raw.value -is [long] -or $a.raw.value -is [decimal])) {
                [pscustomobject]@{Id=$a.id;RawValue=$a.raw.value}
            }
        })
        $capacity=$null
        if ($report.user_capacity.bytes -is [int] -or $report.user_capacity.bytes -is [long] -or $report.user_capacity.bytes -is [decimal]) {
            if ($report.user_capacity.bytes -gt 0) { $capacity=[math]::Round($report.user_capacity.bytes / 1GB,2) }
        }
        $rotation=$null
        if ($report.rotation_rate -is [int] -or $report.rotation_rate -is [long]) { $rotation=$report.rotation_rate }
        $model=$null
        if ($report.model_name -is [string] -and $report.model_name -eq 'KINGSTON SA400S37120G') { $model='KINGSTON SA400S37120G' }
        $lifeRaw=$null
        # Exact observed model/firmware and attribute label only. Do not publish a universal health percentage.
        if ($null -ne $model -and $report.firmware_version -eq 'SBFKB1D1') {
            $life=@($report.ata_smart_attributes.table | Where-Object { $_.id -eq 231 -and $_.name -eq 'SSD_Life_Left' })
            if ($life.Count -eq 1) {
                $v=$life[0].raw.value
                if (($v -is [int] -or $v -is [long]) -and $v -ge 0 -and $v -le 100) { $lifeRaw=$v }
            }
        }
        [pscustomobject]@{Device=$disk;ModelIdentificado=$model;CapacityGiB=$capacity;RotationRate=$rotation;Summary=$summary;AtaRawAttributes=$attrs;KingstonLifeLeftRaw=$lifeRaw}
    } catch {
        # Do not print raw JSON, stderr or exceptions carrying identifiers.
        $reason='collection_or_parse_failed'
        if ($_.Exception.Message -in @('start_failed','timeout_exit_unconfirmed','timeout','output_timeout','invalid_output_size','exit_status_mismatch','unvalidated_version')) { $reason=$_.Exception.Message }
        [pscustomobject]@{Device=$disk;Estado='Indeterminado';Reason=$reason}
        if ($reason -eq 'timeout_exit_unconfirmed') { break }
    } finally { $p.Dispose() }
}
