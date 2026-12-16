# Package only the allowlisted passive runtime.
[CmdletBinding()]
param([string]$OutputRoot)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
if([string]::IsNullOrWhiteSpace($OutputRoot)){$OutputRoot=Join-Path $root 'dist'}
$m=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'portable-manifest.json') -Raw | ConvertFrom-Json
if($m.format -ne 'pc-insight-passive-portable-v1' -or $m.entrypoint -ne 'PC-Insight.cmd'){throw 'Invalid manifest.'}
$paths=@($m.files)
if($paths.Count -ne 15 -or @($paths | Select-Object -Unique).Count -ne $paths.Count){throw 'Invalid file count.'}
$fullRoot=[IO.Path]::GetFullPath($root).TrimEnd('\')+'\'
foreach($relative in $paths){
    if($relative -notmatch '^[a-zA-Z0-9_.-]+(?:/[a-zA-Z0-9_.-]+)*$' -or $relative.Split('/') -contains '..' -or $relative.Split('/') -contains '.'){throw 'Invalid path.'}
    $source=[IO.Path]::GetFullPath((Join-Path $root $relative))
    if(-not $source.StartsWith($fullRoot,[StringComparison]::OrdinalIgnoreCase)){throw 'Path escapes repository.'}
    $item=Get-Item -LiteralPath $source
    if($item.PSIsContainer -or $item.Length -le 0 -or $item.Length -gt 1MB){throw "Unexpected source: $relative"}
    while($item.FullName.StartsWith($fullRoot,[StringComparison]::OrdinalIgnoreCase)){
        if($item.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)){throw "Reparse point: $relative"}
        $item=Get-Item -LiteralPath (Split-Path -Parent $item.FullName)
    }
}
$run=Join-Path $OutputRoot ('pc-insight-passive-rc1-'+[guid]::NewGuid().ToString('N'))
$stage=Join-Path $run 'PC-Insight'
New-Item -ItemType Directory -Path $stage -Force | Out-Null
$hashes=@(foreach($relative in $paths){
    $source=Join-Path $root $relative
    $destination=Join-Path $stage $relative
    New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
    Copy-Item -LiteralPath $source -Destination $destination
    $hash=(Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash
    if($hash -ne (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash){throw 'Copy hash mismatch.'}
    [pscustomobject]@{Path=$relative;SHA256=$hash}
})
$hashes | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $stage 'SHA256SUMS.json') -Encoding UTF8
$zip=Join-Path $run 'PC-Insight-passive-rc1.zip'
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -CompressionLevel Optimal
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive=[IO.Compression.ZipFile]::OpenRead($zip)
try {
    $actual=@($archive.Entries | Where-Object {$_.Name} | ForEach-Object {$_.FullName.Replace('\','/')})
    $expected=@($paths)+@('SHA256SUMS.json')
    if($actual.Count -ne $expected.Count -or @($actual | Select-Object -Unique).Count -ne $actual.Count -or @(Compare-Object ($expected | Sort-Object) ($actual | Sort-Object) -CaseSensitive).Count -ne 0){throw 'ZIP file list mismatch.'}
    foreach($h in $hashes){
        $entry=@($archive.Entries | Where-Object {$_.FullName.Replace('\','/') -ceq $h.Path})
        if($entry.Count -ne 1){throw 'ZIP entry mismatch.'}
        $stream=$entry[0].Open()
        $sha=[Security.Cryptography.SHA256]::Create()
        try{$actualHash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$sha.Dispose();$stream.Dispose()}
        if($actualHash -ne $h.SHA256){throw "ZIP content mismatch: $($h.Path)"}
    }
}finally{$archive.Dispose()}
[pscustomobject]@{Status='PackagedNotCertified';FileCount=$paths.Count;Archive=$zip;SHA256=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash;StressAuthorization='BLOCKED'}
