param(
    [string] $Godot = $env:GODOT_BIN,
    # Run just the named checks, for example -Only boss_contact,rock_collision. Empty runs everything.
    [string[]] $Only = @(),
    # Real rendering without covering the desktop. Keep the same 1080p performance requirements.
    [switch] $Offscreen,
    # Opt in to showing the 1920x1080 benchmark windows (island / check) visibly on screen.
    [switch] $Visible1080p
)

# "powershell -File" hands a comma list over as one string, so split it here.
$Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$script:ran = 0
$ErrorActionPreference = "Stop"
if (-not $Godot -or -not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw "Set -Godot to the Godot 4.7.2 executable."
}
$project = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$results = Join-Path $project ".checks/lagoon"
New-Item -ItemType Directory -Force -Path $results | Out-Null

function Invoke-LagoonCheck {
    param([string]$Name, [string[]]$Options)
    if ($Only.Count -gt 0 -and $Name -notin $Only) { return }
    $script:ran += 1
    if ($Offscreen -and "--headless" -notin $Options) {
        if ("--" -notin $Options) { $Options += "--" }
        if ("--verify-offscreen" -notin $Options) { $Options += "--verify-offscreen" }
    }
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
        ($Name -eq 'view' -and $report -notmatch 'VIEW-CHECK PASS') -or
        ($Name -eq 'board_lap' -and $report -notmatch 'BOARD-LAP-CHECK PASS') -or
        ($Name -eq 'board' -and $report -notmatch 'BOARD-CHECK PASS') -or
        ($Name -eq 'cargo' -and $report -notmatch 'CARGO-CHECK PASS') -or
        ($Name -eq 'vehicle' -and $report -notmatch 'VEHICLE-CHECK PASS') -or
        ($Name -eq 'survival' -and $report -notmatch 'SURVIVAL-CHECK PASS') -or
        ($Name -eq 'boat_op' -and $report -notmatch 'BOAT-OP-CHECK PASS') -or
        ($Name -eq 'boss_rework' -and $report -notmatch 'BOSS-REWORK-CHECK PASS') -or
        ($Name -eq 'summit' -and $report -notmatch 'SUMMIT-CHECK PASS') -or
        ($Name -eq 'remaining' -and $report -notmatch 'REMAINING-CHECK PASS') -or
        ($Name -eq 'day_cycle' -and $report -notmatch 'DAY-CYCLE-CHECK PASS') -or
        ($Name -eq 'boss_duels' -and $report -notmatch 'BOSS-DUELS-CHECK PASS') -or
        ($Name -eq 'crab_pace' -and $report -notmatch 'CRAB-PACE-CHECK PASS') -or
        ($Name -eq 'boss_moves' -and $report -notmatch 'BOSS-MOVES-CHECK PASS') -or
        ($Name -eq 'crab_lifecycle' -and $report -notmatch 'CRAB-LIFECYCLE-CHECK PASS') -or
        ($Name -eq 'disengage' -and $report -notmatch 'DISENGAGE-CHECK PASS') -or
        ($Name -eq 'save_system' -and $report -notmatch 'SAVE-SYSTEM-CHECK PASS') -or
        ($Name -eq 'claw_marks' -and $report -notmatch 'CLAW-MARKS-CHECK PASS') -or
        ($Name -eq 'volley' -and $report -notmatch 'VOLLEY-CHECK PASS') -or
        ($Name -eq 'claw_round' -and $report -notmatch 'CLAW-ROUND-CHECK PASS') -or
        ($Name -eq 'smith' -and $report -notmatch 'SMITH-CHECK PASS') -or
        ($Name -eq 'pistol_upgrade' -and $report -notmatch 'PISTOL-UPGRADE-CHECK PASS') -or
        ($Name -eq 'vitals' -and $report -notmatch 'VITALS-CHECK PASS') -or
        ($Name -eq 'rabbit_quest' -and $report -notmatch 'RABBIT-QUEST-CHECK PASS') -or
        ($Name -eq 'fauna_contact' -and $report -notmatch 'FAUNA-CONTACT-CHECK PASS') -or
        ($Name -eq 'claw' -and $report -notmatch 'CLAW-CHECK PASS') -or
        ($Name -eq 'boss_preview' -and $report -notmatch 'BOSS-PREVIEW-CHECK PASS') -or
        ($Name -eq 'boss_contact' -and $report -notmatch 'BOSS-CONTACT-CHECK PASS') -or
        ($Name -eq 'rock_collision' -and $report -notmatch 'ROCK-COLLISION-CHECK PASS') -or
        ($Name -eq 'grill' -and $report -notmatch 'GRILL-CHECK PASS') -or
        ($Name -eq 'danger' -and $report -notmatch 'DANGER-CHECK PASS') -or
        ($Name -eq 'camp_heat' -and $report -notmatch 'CAMP-HEAT-CHECK PASS') -or
        ($Name -eq 'roast' -and $report -notmatch 'ROAST-CHECK PASS') -or
        ($Name -eq 'cooking' -and $report -notmatch 'COOKING-CHECK PASS') -or
        ($Name -eq 'hut_landing' -and $report -notmatch 'HUT-LANDING-CHECK PASS') -or
        ($Name -in @('map', 'map_window') -and $report -notmatch 'MAP-CHECK PASS') -or
        ($Name -eq 'lore' -and $report -notmatch 'LORE-CHECK PASS') -or
        ($Name -eq 'shore' -and $report -notmatch 'SHORE-CHECK PASS')) {
        throw "Incomplete run or wrong Godot version. See $log"
    }
}

$perfFlags = if ($Visible1080p) { @("--verify-1080p") } else { @("--verify-offscreen", "--verify-1080p") }

Invoke-LagoonCheck -Name "normal" -Options @("--quit-after", "300", "--", "--fresh", "--verify-540p")
Invoke-LagoonCheck -Name "island" -Options (@("--quit-after", "90000", "--script", "res://tools/lagoon/island_check.gd", "--") + $perfFlags)
Invoke-LagoonCheck -Name "reuse" -Options @("--fixed-fps", "60", "--quit-after", "2400", "--script", "res://tools/lagoon/reuse_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "options" -Options @("--fixed-fps", "60", "--quit-after", "18000", "--script", "res://tools/lagoon/island_options_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "tide" -Options @("--fixed-fps", "60", "--quit-after", "4800", "--script", "res://tools/lagoon/tide_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "canopy" -Options @("--fixed-fps", "60", "--quit-after", "1800", "--script", "res://tools/lagoon/canopy_check.gd", "--", "--fresh", "--verify-540p")
Invoke-LagoonCheck -Name "forage" -Options @("--quit-after", "6000", "--script", "res://tools/lagoon/forage_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "explore" -Options @("--fixed-fps", "60", "--quit-after", "5400", "--script", "res://tools/lagoon/explore_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "voyage" -Options @("--fixed-fps", "60", "--quit-after", "18000", "--script", "res://tools/lagoon/voyage_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "reef" -Options @("--fixed-fps", "60", "--quit-after", "9500", "--script", "res://tools/lagoon/reef_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "view" -Options @("--headless", "--fixed-fps", "180", "--quit-after", "3600", "--script", "res://tools/lagoon/view_check.gd", "--", "--op", "--water-lab")
Invoke-LagoonCheck -Name "board" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "1600", "--script", "res://tools/lagoon/board_check.gd")
Invoke-LagoonCheck -Name "board_lap" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "8000", "--script", "res://tools/lagoon/board_lap_check.gd")
Invoke-LagoonCheck -Name "cargo" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "3200", "--script", "res://tools/lagoon/cargo_check.gd", "--", "--op")
Invoke-LagoonCheck -Name "vehicle" -Options @("--fixed-fps", "60", "--quit-after", "1500", "--script", "res://tools/lagoon/vehicle_check.gd", "--", "--verify-offscreen", "--verify-540p")
Invoke-LagoonCheck -Name "survival" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "7200", "--script", "res://tools/lagoon/survival_check.gd", "--", "--op", "--water-lab")
Invoke-LagoonCheck -Name "boat_op" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/boat_op_check.gd")
Invoke-LagoonCheck -Name "boss_rework" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9800", "--script", "res://tools/lagoon/boss_rework_check.gd")
Invoke-LagoonCheck -Name "summit" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9800", "--script", "res://tools/lagoon/summit_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "remaining" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9800", "--script", "res://tools/lagoon/remaining_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "day_cycle" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9800", "--script", "res://tools/lagoon/day_cycle_check.gd", "--", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "boss_duels" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "39000", "--script", "res://tools/lagoon/boss_duels_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "crab_pace" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "2400", "--script", "res://tools/lagoon/crab_pace_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "boss_moves" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "22000", "--script", "res://tools/lagoon/boss_moves_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "crab_lifecycle" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9800", "--script", "res://tools/lagoon/crab_lifecycle_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "disengage" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9800", "--script", "res://tools/lagoon/disengage_check.gd", "--", "--op", "--combat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "claw" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "3000", "--script", "res://tools/lagoon/claw_check.gd", "--", "--op", "--claw-lab")
Invoke-LagoonCheck -Name "boss_preview" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "5000", "--script", "res://tools/lagoon/boss_preview_check.gd", "--", "--op", "--boss-lab")
Invoke-LagoonCheck -Name "boss_contact" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/boss_contact_check.gd")
# The scatter has no instance buffer without a renderer; defaults to a small 540p window (add -Offscreen to hide).
Invoke-LagoonCheck -Name "rock_collision" -Options @("--fixed-fps", "60", "--quit-after", "14000", "--script", "res://tools/lagoon/rock_collision_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "camp_heat" -Options @("--fixed-fps", "60", "--quit-after", "4300", "--script", "res://tools/lagoon/camp_heat_check.gd", "--", "--op", "--heat-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "grill" -Options @("--fixed-fps", "60", "--quit-after", "4300", "--script", "res://tools/lagoon/grill_check.gd", "--", "--op", "--grill-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "danger" -Options @("--fixed-fps", "60", "--quit-after", "4300", "--script", "res://tools/lagoon/danger_check.gd", "--", "--op", "--danger-lab", "--verify-offscreen", "--verify-720p")
Invoke-LagoonCheck -Name "roast" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/roast_check.gd")
Invoke-LagoonCheck -Name "cooking" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9000", "--script", "res://tools/lagoon/cooking_check.gd")
Invoke-LagoonCheck -Name "hut_landing" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/hut_landing_check.gd")
Invoke-LagoonCheck -Name "map" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/map_check.gd")
Invoke-LagoonCheck -Name "map_window" -Options @("--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/map_check.gd", "--", "--verify-720p")
Invoke-LagoonCheck -Name "lore" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/lore_check.gd")
Invoke-LagoonCheck -Name "save_system" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/save_system_check.gd")
Invoke-LagoonCheck -Name "claw_marks" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/claw_marks_check.gd")
Invoke-LagoonCheck -Name "volley" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/volley_check.gd")
Invoke-LagoonCheck -Name "claw_round" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/claw_round_check.gd")
Invoke-LagoonCheck -Name "smith" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/smith_check.gd")
Invoke-LagoonCheck -Name "pistol_upgrade" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/pistol_upgrade_check.gd")
Invoke-LagoonCheck -Name "vitals" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/vitals_check.gd")
Invoke-LagoonCheck -Name "rabbit_quest" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/rabbit_quest_check.gd")
Invoke-LagoonCheck -Name "fauna_contact" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/fauna_contact_check.gd")
Invoke-LagoonCheck -Name "shore" -Options @("--fixed-fps", "60", "--quit-after", "1800", "--script", "res://tools/lagoon/shore_check.gd", "--", "--verify-540p")
Invoke-LagoonCheck -Name "check" -Options (@("--", "--self-check") + $perfFlags)
if ($Only.Count -gt 0 -and $script:ran -ne $Only.Count) {
    throw "Some -Only names match no check: $($script:ran) of $($Only.Count) ran."
}
Write-Output "PASS - 0 Error, 0 Warning"
Write-Output "RAN $($script:ran) checks"
