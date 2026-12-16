# Fixed optional providers; invoked only by the dedicated analysis worker after job attachment.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][object]$Inventory)
$ErrorActionPreference='Stop'
if(-not [PcInsight.PassiveProviderJob]::ConfirmAttached()){throw 'Provider job membership required.'}
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$local=[Environment]::GetFolderPath('LocalApplicationData')
$smart=@();$smartStarted=$null;$smartState='NotConfigured'
$cpuid=[pscustomobject]@{Status='Unavailable';Reason='ApprovedBinaryNotFound'}
$amdRequested=$false
foreach($gpu in @($Inventory.GPU.Data)){
    if($null -ne $gpu -and $gpu.Name -is [string] -and $Inventory.GPU.Status -eq 'OK' -and $gpu.Name -match '\b(?:AMD|Radeon|ATI)\b'){$amdRequested=$true}
}
$cpuidPath=Join-Path $local 'PCInsight\Providers\pc-insight-cpuid.exe'
if(-not (Test-Path -LiteralPath $cpuidPath -PathType Leaf)){
    $cpuidPath=Join-Path $env:USERPROFILE 'Downloads\pc-insight-cpuid-windows-x64\pc-insight-cpuid.exe'
}
if(Test-Path -LiteralPath $cpuidPath -PathType Leaf){
    $cpuid=& (Join-Path $root 'spikes\pc-01k\Read-Cpuid.ps1') -ExecutablePath $cpuidPath
}
# An approved installation and explicit ATA device allowlist are required. Never auto-scan.
$config=Join-Path $local 'PCInsight\ApprovedProviders.json'
if(Test-Path -LiteralPath $config -PathType Leaf){
    $smartState='BlockedInvalidApproval'
    $lock=$null;$sha=$null
    try{
        $item=Get-Item -LiteralPath $config
        if($item.Length -le 0 -or $item.Length -gt 4096){throw 'Invalid provider config.'}
        $approval=Get-Content -LiteralPath $config -Raw | ConvertFrom-Json
        $devices=@($approval.AtaDevices)
        if($approval.SchemaVersion -ne '0.1.0' -or $approval.SmartctlSha256 -isnot [string] -or $approval.SmartctlSha256 -notmatch '^[0-9A-Fa-f]{64}$' -or $devices.Count -lt 1 -or $devices.Count -gt 2){throw 'Invalid provider approval.'}
        foreach($d in $devices){if($d -isnot [string] -or $d -cnotmatch '^/dev/sd[a-z]$'){throw 'Invalid ATA device.'}}
        if(@($devices | Select-Object -Unique).Count -ne $devices.Count){throw 'Duplicate ATA device.'}
        $exe=Join-Path $env:ProgramFiles 'smartmontools\bin\smartctl.exe'
        $bin=Get-Item -LiteralPath $exe
        if($bin.PSIsContainer -or $bin.Length -le 0 -or $bin.Length -gt 30MB -or $bin.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)){throw 'Invalid binary.'}
        $lock=[IO.File]::Open($bin.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
        $sha=[Security.Cryptography.SHA256]::Create()
        $hash=[BitConverter]::ToString($sha.ComputeHash($lock)).Replace('-','')
        if($hash -ine $approval.SmartctlSha256){throw 'Unapproved smartctl hash.'}
        $smartStarted=[DateTime]::UtcNow.ToString('o')
        $smartState='Requested'
        $smart=@(& (Join-Path $root 'spikes\pc-01g\Read-SmartAta.ps1') -SmartctlPath $bin.FullName -Device $devices)
        foreach($d in $devices){if(@($smart | Where-Object Device -eq $d).Count -eq 0){$smart+= [pscustomobject]@{Device=$d;Estado='Indeterminado';Reason='not_collected'}}}
        $smartState='Attempted'
    }catch{if($smartState -eq 'Requested'){$smartState='Unavailable'}}
    finally{if($null -ne $sha){$sha.Dispose()};if($null -ne $lock){$lock.Dispose()}}
}
[pscustomobject]@{Smart=$smart;SmartState=$smartState;SmartStartedAtUtc=$smartStarted;Cpuid=$cpuid;IncludeAmdThermal=$amdRequested;StressAuthorization='BLOCKED'}
