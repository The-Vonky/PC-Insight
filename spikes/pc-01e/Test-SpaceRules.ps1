$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Space-Rules.ps1')
$original=[System.Threading.Thread]::CurrentThread.CurrentCulture
$count=0
try {
    foreach ($culture in @('pt-BR','en-US')) {
        [System.Threading.Thread]::CurrentThread.CurrentCulture=[System.Globalization.CultureInfo]::GetCultureInfo($culture)
        $cases=@(
            @{Json='1.9';Expected='Alta'},
            @{Json='0';Expected='Alta'},
            @{Json='4.99';Expected='Alta'},
            @{Json='5';Expected='Investigar'},
            @{Json='9.99';Expected='Investigar'},
            @{Json='10';Expected='Sem alerta'},
            @{Json='100';Expected='Sem alerta'},
            @{Json='100.1';Expected='Indeterminado'},
            @{Json='-1';Expected='Indeterminado'},
            @{Json='null';Expected='Indeterminado'},
            @{Json='"1.9"';Expected='Indeterminado'},
            @{Json='true';Expected='Indeterminado'}
        )
        foreach ($case in $cases) {
            $obj=ConvertFrom-Json ('{"FreePercent":'+$case.Json+'}')
            $got=Get-PcInsightSpacePriority $obj.FreePercent
            if ($got -ne $case.Expected) { throw "$culture $($case.Json): expected $($case.Expected), got $got" }
            $count++
        }
    }
} finally { [System.Threading.Thread]::CurrentThread.CurrentCulture=$original }
Write-Host "$count space rule cases passed (pt-BR and en-US)."
