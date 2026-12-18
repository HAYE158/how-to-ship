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
        ($Name -eq 'tide' -and $report -notmatch 'TIDE-CHECK PASS') -or
        ($Name -eq 'canopy' -and $report -notmatch 'CANOPY-CHECK PASS') -or
        ($Name -eq 'reuse' -and $report -notmatch 'REUSE-CHECK PASS') -or
        ($Name -eq 'options' -and $report -notmatch 'ISLAND-OPTIONS-CHECK PASS') -or
        ($Name -eq 'island' -and $report -notmatch 'ISLAND-CHECK PASS') -or
        ($Name -eq 'forage' -and $report -notmatch 'FORAGE-CHECK PASS') -or
        ($Name -eq 'explore' -and $report -notmatch 'EXPLORE-CHECK PASS') -or
        ($Name -eq 'voyage' -and $report -notmatch 'VOYAGE-CHECK PASS') -or
        ($Name -eq 'reef' -and $report -notmatch 'REEF-CHECK PASS') -or
        ($Name -eq 'boat_op' -and $report -notmatch 'BOAT-OP-CHECK PASS') -or
        ($Name -eq 'boss_rework' -and $report -notmatch 'BOSS-REWORK-CHECK PASS') -or
        ($Name -eq 'save_system' -and $report -notmatch 'SAVE-SYSTEM-CHECK PASS') -or
        ($Name -eq 'pistol_upgrade' -and $report -notmatch 'PISTOL-UPGRADE-CHECK PASS') -or
        ($Name -eq 'shore' -and $report -notmatch 'SHORE-CHECK PASS')) {
        throw "Incomplete run or wrong Godot version. See $log"
    }
}

Invoke-LagoonCheck -Name "normal" -Options @("--quit-after", "300", "--", "--fresh")
Invoke-LagoonCheck -Name "island" -Options @("--quit-after", "90000", "--script", "res://tools/lagoon/island_check.gd")
Invoke-LagoonCheck -Name "reuse" -Options @("--fixed-fps", "60", "--quit-after", "2400", "--script", "res://tools/lagoon/reuse_check.gd")
Invoke-LagoonCheck -Name "options" -Options @("--fixed-fps", "60", "--quit-after", "18000", "--script", "res://tools/lagoon/island_options_check.gd")
Invoke-LagoonCheck -Name "tide" -Options @("--fixed-fps", "60", "--quit-after", "4800", "--script", "res://tools/lagoon/tide_check.gd")
Invoke-LagoonCheck -Name "canopy" -Options @("--fixed-fps", "60", "--quit-after", "1800", "--script", "res://tools/lagoon/canopy_check.gd", "--", "--fresh")
Invoke-LagoonCheck -Name "forage" -Options @("--quit-after", "6000", "--script", "res://tools/lagoon/forage_check.gd")
Invoke-LagoonCheck -Name "explore" -Options @("--fixed-fps", "60", "--quit-after", "5400", "--script", "res://tools/lagoon/explore_check.gd")
Invoke-LagoonCheck -Name "voyage" -Options @("--fixed-fps", "60", "--quit-after", "18000", "--script", "res://tools/lagoon/voyage_check.gd")
Invoke-LagoonCheck -Name "reef" -Options @("--fixed-fps", "60", "--quit-after", "9500", "--script", "res://tools/lagoon/reef_check.gd")
Invoke-LagoonCheck -Name "boat_op" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/boat_op_check.gd")
Invoke-LagoonCheck -Name "boss_rework" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/boss_rework_check.gd")
Invoke-LagoonCheck -Name "save_system" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/save_system_check.gd")
Invoke-LagoonCheck -Name "pistol_upgrade" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/pistol_upgrade_check.gd")
Invoke-LagoonCheck -Name "shore" -Options @("--fixed-fps", "60", "--quit-after", "1800", "--script", "res://tools/lagoon/shore_check.gd")
Invoke-LagoonCheck -Name "check" -Options @("--", "--self-check")
Write-Output "PASS - 0 Error, 0 Warning"
