param(
    [string] $Godot = $env:GODOT_BIN,
    # Run just the named checks, for example -Only boss_contact,rock_collision. Empty runs everything.
    [string[]] $Only = @()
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
        ($Name -eq 'vitals' -and $report -notmatch 'VITALS-CHECK PASS') -or
        ($Name -eq 'fauna_contact' -and $report -notmatch 'FAUNA-CONTACT-CHECK PASS') -or
        ($Name -eq 'boss_contact' -and $report -notmatch 'BOSS-CONTACT-CHECK PASS') -or
        ($Name -eq 'rock_collision' -and $report -notmatch 'ROCK-COLLISION-CHECK PASS') -or
        ($Name -eq 'roast' -and $report -notmatch 'ROAST-CHECK PASS') -or
        ($Name -eq 'cooking' -and $report -notmatch 'COOKING-CHECK PASS') -or
        ($Name -eq 'hut_landing' -and $report -notmatch 'HUT-LANDING-CHECK PASS') -or
        ($Name -eq 'map' -and $report -notmatch 'MAP-CHECK PASS') -or
        ($Name -eq 'shore' -and $report -notmatch 'SHORE-CHECK PASS')) {
        throw "Incomplete run or wrong Godot version. See $log"
    }
}

$perfWindowArgs = @("--windowed", "--resolution", "1920x1080")
try {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    if ($screen.Width -le 1920 -and $screen.Height -le 1080) {
        $perfWindowArgs = @("--fullscreen")
    }
} catch {
    $perfWindowArgs = @("--fullscreen")
}

Invoke-LagoonCheck -Name "normal" -Options @("--quit-after", "300", "--", "--fresh")
Invoke-LagoonCheck -Name "island" -Options ($perfWindowArgs + @("--quit-after", "90000", "--script", "res://tools/lagoon/island_check.gd"))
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
Invoke-LagoonCheck -Name "boss_contact" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/boss_contact_check.gd")
# The scatter has no instance buffer without a renderer, so this one runs in an off-screen window.
Invoke-LagoonCheck -Name "rock_collision" -Options @("--windowed", "--resolution", "960x540", "--position", "-3200,-3200", "--fixed-fps", "60", "--quit-after", "14000", "--script", "res://tools/lagoon/rock_collision_check.gd")
Invoke-LagoonCheck -Name "roast" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/roast_check.gd")
Invoke-LagoonCheck -Name "cooking" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "9000", "--script", "res://tools/lagoon/cooking_check.gd")
Invoke-LagoonCheck -Name "hut_landing" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/hut_landing_check.gd")
Invoke-LagoonCheck -Name "map" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/map_check.gd")
Invoke-LagoonCheck -Name "save_system" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/save_system_check.gd")
Invoke-LagoonCheck -Name "pistol_upgrade" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/pistol_upgrade_check.gd")
Invoke-LagoonCheck -Name "vitals" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/vitals_check.gd")
Invoke-LagoonCheck -Name "fauna_contact" -Options @("--headless", "--fixed-fps", "60", "--quit-after", "6000", "--script", "res://tools/lagoon/fauna_contact_check.gd")
Invoke-LagoonCheck -Name "shore" -Options @("--fixed-fps", "60", "--quit-after", "1800", "--script", "res://tools/lagoon/shore_check.gd")
Invoke-LagoonCheck -Name "check" -Options ($perfWindowArgs + @("--", "--self-check"))
if ($Only.Count -gt 0 -and $script:ran -ne $Only.Count) {
    throw "Some -Only names match no check: $($script:ran) of $($Only.Count) ran."
}
Write-Output "PASS - 0 Error, 0 Warning"
if ($Only.Count -gt 0) { Write-Output "RAN $($script:ran) checks" }
