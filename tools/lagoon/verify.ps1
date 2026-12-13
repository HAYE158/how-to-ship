param(
    [string] $Godot = $env:GODOT_BIN
)

$ErrorActionPreference = "Stop"
if (-not $Godot -or -not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw "Set -Godot to the Godot 4.7.2 executable."
}
$project = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$results = Join-Path $project ".checks/lagoon"
New-Item -ItemType Directory -Force -Path $results | Out-Null

function Invoke-LagoonCheck {
    param([string]$Name, [string[]]$Options)
    $log = Join-Path $results "$Name.log"
    $stream = & $Godot --path $project --log-file $log @Options 2>&1 | Out-String
    $code = $LASTEXITCODE
    $report = Get-Content -LiteralPath $log -Raw -Encoding UTF8
    Write-Output $report
    if ($code -ne 0 -or "$stream`n$report" -match '(?im)\b(error|warning|failed|fail|cancelled)\b') {
        throw "$Name failed (exit $code). See $log"
    }
    if ($report -notmatch 'Godot Engine v4\.7\.2\.stable' -or
        ($Name -eq 'check' -and $report -notmatch 'SELF-CHECK PASS') -or
        ($Name -eq 'forage' -and $report -notmatch 'FORAGE-CHECK PASS')) {
        throw "Incomplete run or wrong Godot version. See $log"
    }
}

Invoke-LagoonCheck -Name "normal" -Options @("--quit-after", "300")
Invoke-LagoonCheck -Name "forage" -Options @("--quit-after", "6000", "--script", "res://tools/lagoon/forage_check.gd")
Invoke-LagoonCheck -Name "check" -Options @("--", "--self-check")
Write-Output "PASS - 0 Error, 0 Warning"
