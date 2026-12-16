# Desktop prototype. Windows PowerShell 5.1, WinForms, no additional dependencies.
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$principal=New-Object Security.Principal.WindowsPrincipal($identity)
if($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Use uma sessao sem elevacao.'}
$local=[Environment]::GetFolderPath('LocalApplicationData')
if([string]::IsNullOrWhiteSpace($local)){throw 'Pasta local indisponivel.'}
$worker=Join-Path $PSScriptRoot 'Invoke-PassiveAnalysis.ps1'
$form=New-Object Windows.Forms.Form
$form.Text='PC Insight | Diagnostico local'
$form.ClientSize=New-Object Drawing.Size(620,455)
$form.MinimumSize=New-Object Drawing.Size(636,494)
$form.StartPosition='CenterScreen'
$form.BackColor=[Drawing.Color]::FromArgb(16,21,29)
$form.ForeColor=[Drawing.Color]::White
$form.Font=New-Object Drawing.Font('Segoe UI',11)
function Add-PcInsightLabel($Text,$X,$Y,$W,$H,$Size){
    $l=New-Object Windows.Forms.Label
    $l.Text=$Text;$l.Location=New-Object Drawing.Point($X,$Y);$l.Size=New-Object Drawing.Size($W,$H)
    $l.Font=New-Object Drawing.Font('Segoe UI',$Size)
    $form.Controls.Add($l)
    return $l
}
$null=Add-PcInsightLabel 'PC Insight' 24 20 550 45 26
$null=Add-PcInsightLabel 'Analise passiva do computador' 27 72 550 30 14
$null=Add-PcInsightLabel 'Perfil de utilizacao' 27 119 550 24 11
$combo=New-Object Windows.Forms.ComboBox
$combo.Location=New-Object Drawing.Point(27,147)
$combo.Size=New-Object Drawing.Size(560,32)
$combo.DropDownStyle='DropDownList'
$combo.Items.AddRange([object[]]@('Administrativo','Contabilidade','Desenvolvimento','Gaming','Edicao','IA'))
$combo.SelectedIndex=1
$form.Controls.Add($combo)
$optional=New-Object Windows.Forms.CheckBox
$optional.Text='Incluir provedores avancados disponiveis (somente leitura)'
$optional.ForeColor=[Drawing.Color]::White
$optional.Location=New-Object Drawing.Point(27,185)
$optional.Size=New-Object Drawing.Size(560,30)
$optional.Checked=$false
$form.Controls.Add($optional)
$start=New-Object Windows.Forms.Button
$start.Text='Analisar computador'
$start.Location=New-Object Drawing.Point(27,228)
$start.Size=New-Object Drawing.Size(350,44)
$start.BackColor=[Drawing.Color]::FromArgb(40,116,112)
$start.ForeColor=[Drawing.Color]::White
$form.Controls.Add($start)
$open=New-Object Windows.Forms.Button
$open.Text='Abrir relatorio'
$open.Location=New-Object Drawing.Point(390,228)
$open.Size=New-Object Drawing.Size(197,44)
$open.ForeColor=[Drawing.Color]::Black
$open.BackColor=[Drawing.Color]::White
$open.Enabled=$false
$form.Controls.Add($open)
$cancel=New-Object Windows.Forms.Button
$cancel.Text='Cancelar analise'
$cancel.Location=New-Object Drawing.Point(27,282)
$cancel.Size=New-Object Drawing.Size(560,35)
$cancel.ForeColor=[Drawing.Color]::Black
$cancel.BackColor=[Drawing.Color]::White
$cancel.Enabled=$false
$form.Controls.Add($cancel)
$status=Add-PcInsightLabel 'Pronto. Nenhum teste de carga sera executado.' 27 332 560 64 11
$null=Add-PcInsightLabel 'Experimental | Offline | Sem elevacao | Stress bloqueado' 27 423 560 23 9
$state=@{Process=$null;Watch=$null;Run=$null;Dashboard=$null;Out=$null;Err=$null}
$timer=New-Object Windows.Forms.Timer
$timer.Interval=250
function Stop-PcInsightWorker {
    if($null -ne $state.Process -and -not $state.Process.HasExited){
        $state.Process.Kill()
        return $state.Process.WaitForExit(5000)
    }
    return $true
}
function Reset-PcInsightUi {
    $timer.Stop()
    if($null -ne $state.Process){$state.Process.Dispose();$state.Process=$null}
    $start.Enabled=$true;$combo.Enabled=$true;$optional.Enabled=$true;$cancel.Enabled=$false
}
$start.Add_Click({
    try {
        $start.Enabled=$false;$combo.Enabled=$false;$optional.Enabled=$false;$open.Enabled=$false;$cancel.Enabled=$false;$state.Dashboard=$null
        $state.Run=Join-Path $local ('PCInsight\Desktop\'+[guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $state.Run | Out-Null
        $p=New-Object Diagnostics.Process
        $p.StartInfo.FileName=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $p.StartInfo.Arguments='-NoLogo -NoProfile -NonInteractive -File "{0}" -Profile {1} -RunDirectory "{2}"' -f $worker,$combo.SelectedItem,$state.Run
        if($optional.Checked){$p.StartInfo.Arguments+=' -IncludeOptionalProviders'}
        $p.StartInfo.UseShellExecute=$false;$p.StartInfo.CreateNoWindow=$true
        $p.StartInfo.RedirectStandardOutput=$true;$p.StartInfo.RedirectStandardError=$true
        if(-not $p.Start()){$p.Dispose();throw 'Falha ao iniciar coleta.'}
        $state.Process=$p
        $null=$p.Handle
        $state.Out=$p.StandardOutput.ReadToEndAsync()
        $state.Err=$p.StandardError.ReadToEndAsync()
        $state.Watch=[Diagnostics.Stopwatch]::StartNew()
        $status.Text='Coletando inventario e telemetria passiva...'
        $cancel.Enabled=$true
        $timer.Start()
    } catch {
        try{if(-not (Stop-PcInsightWorker)){throw 'Encerramento nao confirmado.'};Reset-PcInsightUi}catch{$status.Text='Falha; encerramento nao confirmado. Feche apenas apos verificar o processo.';return}
        $status.Text='Falha ao iniciar: '+$_.Exception.Message
    }
})
$timer.Add_Tick({
    try {
        if($state.Process.HasExited){
            if($state.Process.ExitCode -ne 0){throw ('Coleta falhou (codigo '+$state.Process.ExitCode+').')}
            $resultPath=Join-Path $state.Run 'result.json'
            $resultFile=Get-Item -LiteralPath $resultPath
            if($resultFile.Length -le 0 -or $resultFile.Length -gt 64KB){throw 'Resultado invalido.'}
            $result=Get-Content -LiteralPath $resultPath -Raw | ConvertFrom-Json
            $dashboardRoot=[IO.Path]::GetFullPath((Join-Path $local 'PCInsight\Dashboard')+'\')
            $candidate=[IO.Path]::GetFullPath([string]$result.DashboardPath)
            if($result.Status -ne 'Completed' -or $result.Profile -ne $combo.SelectedItem -or $result.StressAuthorization -ne 'BLOCKED' -or -not $candidate.StartsWith($dashboardRoot,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($candidate) -ne 'pc-insight.html' -or -not (Test-Path -LiteralPath $candidate -PathType Leaf)){throw 'Resultado nao confirmado.'}
            $state.Dashboard=$candidate;$open.Enabled=$true
            $status.Text='Analise concluida. Abra o relatorio para visualizar os dados.'
            Reset-PcInsightUi
        } elseif($state.Watch.Elapsed.TotalSeconds -ge 300){
            if(-not (Stop-PcInsightWorker)){throw 'Tempo limite; encerramento nao confirmado.'}
            $status.Text='Tempo limite atingido. Nenhum resultado completo publicado.'
            Reset-PcInsightUi
        } else {
            $stage='Inventory'
            try {
                $stageFile=Join-Path $state.Run 'stage.txt'
                if(Test-Path -LiteralPath $stageFile -PathType Leaf){
                    if((Get-Item -LiteralPath $stageFile).Length -le 64){$stage=(Get-Content -LiteralPath $stageFile -Raw).Trim()}
                }
            } catch {}
            $stageLabel=switch -Exact ($stage){
                'Inventory' {'Inventario de hardware'}
                'Providers' {'Provedores avancados (somente leitura)'}
                'Telemetry' {'Telemetria passiva'}
                'Report' {'Gerando relatorio'}
                default {'Processando analise passiva'}
            }
            $status.Text=$stageLabel+' | '+[int]$state.Watch.Elapsed.TotalSeconds+' s'
        }
    } catch {
        $message=$_.Exception.Message
        try{
            if(-not (Stop-PcInsightWorker)){throw 'Encerramento nao confirmado.'}
            if($null -ne $state.Err -and $state.Err.IsCompleted -and -not $state.Err.IsFaulted){
                $errText=$state.Err.Result
                if($errText){$errText | Set-Content -LiteralPath (Join-Path $state.Run 'stderr.txt') -Encoding UTF8}
            }
            Reset-PcInsightUi
            $status.Text=$message+' Relatorios parciais permanecem locais.'
        }catch{$status.Text='Encerramento nao confirmado. Verifique o processo local.';$timer.Stop()}
    }
})
$cancel.Add_Click({
    $cancel.Enabled=$false
    $timer.Stop()
    try {
        if(-not (Stop-PcInsightWorker)){throw 'Encerramento nao confirmado.'}
        Reset-PcInsightUi
        $state.Dashboard=$null;$open.Enabled=$false
        $status.Text='Analise cancelada. Arquivos parciais podem permanecer locais.'
    } catch {
        $status.Text='Encerramento nao confirmado. Tente cancelar novamente ou verifique o processo local.'
        $cancel.Enabled=$true
    }
})
$open.Add_Click({if($state.Dashboard -and (Test-Path -LiteralPath $state.Dashboard -PathType Leaf)){Invoke-Item -LiteralPath $state.Dashboard}})
$form.Add_FormClosing({
    param($sender,$e)
    if($null -ne $state.Process -and -not $state.Process.HasExited){
        try{if(-not (Stop-PcInsightWorker)){$e.Cancel=$true;return}}catch{$e.Cancel=$true;return}
    }
    Reset-PcInsightUi
})
try{[void]$form.ShowDialog()}finally{$timer.Dispose();$form.Dispose()}
