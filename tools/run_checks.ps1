<#
.SYNOPSIS
    《如何开船》headless 回归门禁：一条命令跑完全部自动化检查。

.DESCRIPTION
    依次执行单进程检查（水域、生态、枪械、资产审计），再跑双进程 ENet 局域网检查。
    每条用例的完整输出写入 .checks/<时间戳>/，最后汇总 PASS/FAIL；任一失败退出码为 1。

.PARAMETER Godot
    Godot 4.7 控制台版可执行文件路径。留空时依次尝试：
    $env:GODOT_BIN → PATH 中的 godot → 仓库根目录/上级目录的 Godot*_console.exe。

.PARAMETER SkipLan
    跳过双进程局域网检查（修改了非联机逻辑、只想快速回归时用）。

.PARAMETER SkipAudit
    跳过资产审计（只想跑玩法用例时用；审计会重写 docs/asset_quality_audit.md）。

.PARAMETER LanTimeoutSec
    局域网双进程检查的超时秒数，默认 300。

.EXAMPLE
    powershell -File tools\run_checks.ps1
    powershell -File tools\run_checks.ps1 -Godot "C:\Godot\Godot_v4.7.2-stable_win64_console.exe" -SkipLan

.NOTES
    新增用例时，在 $checks 里追加一条即可；局域网用例固定走 host/guest 两进程。
#>
[CmdletBinding()]
param(
    [string]$Godot = "",
    [switch]$SkipLan,
    [switch]$SkipAudit,
    [int]$LanTimeoutSec = 300
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$logRoot = Join-Path $root ".checks"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logDir = Join-Path $logRoot $stamp
$script:godotBin = $null
$script:results = New-Object System.Collections.Generic.List[object]

function Resolve-GodotPath {
    param([string]$Explicit)
    if ($Explicit) {
        if (-not (Test-Path -LiteralPath $Explicit)) { throw "找不到 Godot：$Explicit" }
        return (Resolve-Path -LiteralPath $Explicit).Path
    }
    if ($env:GODOT_BIN -and (Test-Path -LiteralPath $env:GODOT_BIN)) {
        return (Resolve-Path -LiteralPath $env:GODOT_BIN).Path
    }
    $onPath = Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($onPath) { return $onPath.Source }
    $searchRoots = @($root, (Split-Path -Parent $root))
    foreach ($dir in $searchRoots) {
        $hit = Get-ChildItem -LiteralPath $dir -Filter "Godot*_console.exe" -File -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    throw "找不到 Godot 可执行文件。请用 -Godot 指定，或设置 `$env:GODOT_BIN。"
}

function Add-Result {
    param([string]$Name, [bool]$Passed, [double]$Seconds, [string]$Log)
    $script:results.Add([pscustomobject]@{
            Name    = $Name
            Passed  = $Passed
            Seconds = [math]::Round($Seconds, 1)
            Log     = $Log
        })
}

function Invoke-SingleCheck {
    param([string]$Name, [string]$ScriptPath)
    $log = Join-Path $logDir "$Name.log"
    Write-Host "==> $Name" -ForegroundColor Cyan
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $output = & $script:godotBin --headless --path $root --script $ScriptPath 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prevEap
    $sw.Stop()
    $output | Set-Content -LiteralPath $log -Encoding utf8
    $output | Where-Object { $_ -match '^(PASS|FAIL|METRIC)' } | ForEach-Object { Write-Host "    $_" }
    # Godot can return 0 even after reporting script errors or leaked nodes during cleanup.
    $diagnostics = @($output -match '^(SCRIPT ERROR|ERROR|WARNING|FAIL):')
    $diagnostics | ForEach-Object { Write-Host "    $_" -ForegroundColor Red }
    Add-Result -Name $Name -Passed ($code -eq 0 -and $diagnostics.Count -eq 0) -Seconds $sw.Elapsed.TotalSeconds -Log $log
}

function Invoke-LanCheck {
    $name = "shore_lan_check"
    $hostLog = Join-Path $logDir "$name.host.log"
    $guestLog = Join-Path $logDir "$name.guest.log"
    $hostErr = Join-Path $logDir "$name.host.err.log"
    $guestErr = Join-Path $logDir "$name.guest.err.log"
    Write-Host "==> $name (host + guest, UDP 7000)" -ForegroundColor Cyan
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $common = @("--headless", "--path", $root, "--script", "res://tests/shore_lan_check.gd", "--")
    $hostProc = Start-Process -FilePath $script:godotBin -ArgumentList ($common + @("host")) `
        -RedirectStandardOutput $hostLog -RedirectStandardError $hostErr -PassThru -NoNewWindow
    $null = $hostProc.Handle
    Start-Sleep -Seconds 2
    $guestProc = Start-Process -FilePath $script:godotBin -ArgumentList ($common + @("guest", "127.0.0.1")) `
        -RedirectStandardOutput $guestLog -RedirectStandardError $guestErr -PassThru -NoNewWindow
    $null = $guestProc.Handle

    $deadline = (Get-Date).AddSeconds($LanTimeoutSec)
    while (-not $hostProc.HasExited -or -not $guestProc.HasExited) {
        if ((Get-Date) -gt $deadline) {
            Write-Host "    LAN 超时，终止双进程" -ForegroundColor Yellow
            foreach ($p in @($hostProc, $guestProc)) {
                if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
            }
            break
        }
        Start-Sleep -Milliseconds 500
        $hostProc.Refresh()
        $guestProc.Refresh()
    }
    if ($hostProc.HasExited) { $hostProc.WaitForExit() }
    if ($guestProc.HasExited) { $guestProc.WaitForExit() }
    $sw.Stop()
    $hostText = Get-Content -LiteralPath $hostLog -ErrorAction SilentlyContinue
    $guestText = Get-Content -LiteralPath $guestLog -ErrorAction SilentlyContinue
    $diagnostics = @(Select-String -LiteralPath $hostLog, $guestLog, $hostErr, $guestErr -Pattern '^(SCRIPT ERROR|ERROR|WARNING|FAIL):')
    $diagnostics | ForEach-Object { Write-Host "    $_" -ForegroundColor Red }
    $passed = ($hostProc.HasExited -and $guestProc.HasExited -and $diagnostics.Count -eq 0 -and
        $hostProc.ExitCode -eq 0 -and $guestProc.ExitCode -eq 0 -and
        ($hostText -match '^LAN HOST: PASS').Count -gt 0 -and
        ($guestText -match '^LAN GUEST: PASS').Count -gt 0)
    $hostText | Where-Object { $_ -match '^(PASS|FAIL|METRIC|LAN)' } | ForEach-Object { Write-Host "    host   $_" }
    $guestText | Where-Object { $_ -match '^(PASS|FAIL|METRIC|LAN)' } | ForEach-Object { Write-Host "    guest  $_" }
    Add-Result -Name $name -Passed $passed -Seconds $sw.Elapsed.TotalSeconds -Log $logDir
}

if (-not (Test-Path -LiteralPath $logRoot)) {
    New-Item -ItemType Directory -Path $logRoot | Out-Null
}
New-Item -ItemType Directory -Path $logDir | Out-Null

$script:godotBin = Resolve-GodotPath -Explicit $Godot
Write-Host "Godot : $script:godotBin"
Write-Host "Root  : $root"
Write-Host "Logs  : $logDir`n"

$checks = @(
    @{ Name = "shore_water_zones_check"; Script = "res://tests/shore_water_zones_check.gd" },
    @{ Name = "shore_ecology_check"; Script = "res://tests/shore_ecology_check.gd" },
    @{ Name = "shore_firearm_check"; Script = "res://tests/shore_firearm_check.gd" },
    @{ Name = "shore_camp_check"; Script = "res://tests/shore_camp_check.gd" }
)
if (-not $SkipAudit) {
    $checks += @{ Name = "asset_audit_check"; Script = "res://tests/asset_audit_check.gd" }
}

foreach ($check in $checks) {
    Invoke-SingleCheck -Name $check.Name -ScriptPath $check.Script
}
if (-not $SkipLan) {
    Invoke-LanCheck
}

Write-Host "`n=== 汇总 ===" -ForegroundColor Cyan
$script:results | Format-Table Name, Passed, Seconds, Log -AutoSize
$failed = @($script:results | Where-Object { -not $_.Passed })
if ($failed.Count -gt 0) {
    Write-Host ("FAIL：{0}/{1} 项未通过" -f $failed.Count, $script:results.Count) -ForegroundColor Red
    exit 1
}
Write-Host ("PASS：{0} 项全部通过" -f $script:results.Count) -ForegroundColor Green
exit 0
