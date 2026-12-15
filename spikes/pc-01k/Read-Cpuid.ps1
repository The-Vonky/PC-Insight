# PC-01K: invoke the single approved CPUID build, with bounded runtime.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ExecutablePath)
$ErrorActionPreference='Stop'
$expected='4A53678C71459FF9D3561032D8BEA9FB6D6854146DCD553CA67D35E8FD45EC08'
$revision='1dd83816243d00e31e588fc68fbc3f66a6c998aa'
$build='d5e046e9d721e68e4fa08bf497b233c316ebf1ad'
$stream=$null
$sha=$null
$proc=$null
$started=$false
$reason='collection_failed'
try {
    $reason='invalid_executable'
    $file=Get-Item -LiteralPath $ExecutablePath
    if ($file.PSIsContainer -or $file.Name -ne 'pc-insight-cpuid.exe' -or $file.Length -le 0 -or $file.Length -gt 10MB -or $file.FullName.StartsWith('\\')) { throw 'Invalid executable.' }
    $reason='hash_mismatch'
    $stream=[System.IO.File]::Open($file.FullName,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::Read)
    $sha=[System.Security.Cryptography.SHA256]::Create()
    $hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')
    if ($hash -cne $expected) { throw 'Unexpected executable hash.' }
    $reason='process_start_failed'
    $proc=New-Object System.Diagnostics.Process
    $proc.StartInfo.FileName=$file.FullName
    $proc.StartInfo.WorkingDirectory=$file.DirectoryName
    $proc.StartInfo.UseShellExecute=$false
    $proc.StartInfo.CreateNoWindow=$true
    $proc.StartInfo.RedirectStandardOutput=$true
    $proc.StartInfo.RedirectStandardError=$true
    if (-not $proc.Start()) { throw 'Process did not start.' }
    $started=$true
    $reason='process_timeout'
    $stdout=$proc.StandardOutput.ReadToEndAsync()
    $stderr=$proc.StandardError.ReadToEndAsync()
    if (-not $proc.WaitForExit(10000)) { throw 'Timeout.' }
    if (-not $stdout.Wait(2000) -or -not $stderr.Wait(2000)) { throw 'Output timeout.' }
    $reason='invalid_output'
    if ($proc.ExitCode -ne 0 -or $stdout.Result.Length -gt 65536 -or $stderr.Result.Length -ne 0) { throw 'Unexpected process output.' }
    $j=ConvertFrom-Json -InputObject $stdout.Result
    if ($j.schema_version -ne '0.1.0' -or $j.status -ne 'reported' -or $j.source -ne 'cpuzeez-cpuid' -or $j.source_revision -ne $revision -or $j.scope -ne 'executing_logical_cpu') { throw 'Unexpected contract.' }
    if ($j.vendor -isnot [string] -or $j.vendor -notmatch '^[A-Za-z0-9 ]{12}$') { throw 'Unexpected vendor.' }
    if ($null -ne $j.brand -and ($j.brand -isnot [string] -or $j.brand.Length -gt 128 -or $j.brand -match '[\x00-\x1f]')) { throw 'Unexpected brand.' }
    foreach ($k in @('family','model','stepping')) {
        $v=$j.$k
        if (($v -isnot [int] -and $v -isnot [long]) -or $v -lt 0 -or $v -gt 65535) { throw 'Unexpected signature.' }
    }
    if ($null -eq $j.cpuid_instruction_flags -or $null -eq $j.cache_descriptors -or @($j.cpuid_instruction_flags).Count -gt 128 -or @($j.cache_descriptors).Count -gt 64) { throw 'Unexpected arrays.' }
    $flags=@(foreach ($flag in $j.cpuid_instruction_flags) {
        if ($flag -isnot [string] -or $flag.Length -gt 256 -or $flag -match '[\x00-\x1f]') { throw 'Unexpected flag.' }
        $flag
    })
    $caches=@(foreach ($c in $j.cache_descriptors) {
        if ($c.kind -notin @('D','I','U')) { throw 'Unexpected cache kind.' }
        foreach ($k in @('level','bytes','ways','line_bytes','sharing')) {
            $v=$c.$k
            if (($v -isnot [int] -and $v -isnot [long]) -or $v -lt 0 -or $v -gt 1099511627776) { throw 'Unexpected cache value.' }
        }
        if ($c.level -lt 1 -or $c.level -gt 8 -or $c.bytes -lt 1 -or $c.line_bytes -lt 1 -or $c.sharing -lt 1) { throw 'Unexpected cache descriptor.' }
        [pscustomobject]@{Level=$c.level;Kind=$c.kind;Bytes=$c.bytes;Ways=$c.ways;LineBytes=$c.line_bytes;Sharing=$c.sharing}
    })
    [pscustomobject]@{Status='Reported';Source='cpuzeez-cpuid';SourceRevision=$revision;BuildCommit=$build;ExecutableSha256=$hash;CollectedAtUtc=[DateTime]::UtcNow.ToString('o');Scope=$j.scope;Vendor=$j.vendor;Brand=$j.brand;Family=$j.family;Model=$j.model;Stepping=$j.stepping;InstructionFlags=$flags;CacheDescriptors=$caches;Limit='Current logical CPU only; hardware flags do not establish OS-enabled features. Not a performance or health test.'}
} catch {
    [pscustomobject]@{Status='Unavailable';Reason=$reason;CollectedAtUtc=[DateTime]::UtcNow.ToString('o')}
} finally {
    if ($null -ne $proc) {
        if ($started) { try { if (-not $proc.HasExited) { $proc.Kill(); $null=$proc.WaitForExit(2000) } } catch {} }
        $proc.Dispose()
    }
    if ($null -ne $sha) { $sha.Dispose() }
    if ($null -ne $stream) { $stream.Dispose() }
}
