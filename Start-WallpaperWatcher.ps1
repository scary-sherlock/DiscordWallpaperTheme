# ============================================================
# Start-WallpaperWatcher.ps1
# Watches TranscodedWallpaper + CachedFiles for changes.
# On change -> re-runs Get-WallpaperColors.ps1
# Keep this running hidden via Scheduled Task.
# ============================================================
$ErrorActionPreference = "Continue"
$ScriptDir = $PSScriptRoot
if (-not $ScriptDir) { $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path }
$Extractor = Join-Path $ScriptDir "Get-WallpaperColors.ps1"
$ThemesFolder = "$env:APPDATA\Microsoft\Windows\Themes"
$CachedFolder = Join-Path $ThemesFolder "CachedFiles"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$global:LastRun = [DateTime]::MinValue

function Show-Toast($msg) {
    try {
        $n = New-Object System.Windows.Forms.NotifyIcon
        $n.Icon = [System.Drawing.SystemIcons]::Information
        $n.BalloonTipTitle = "Discord Wallpaper Theme"
        $n.BalloonTipText = $msg
        $n.Visible = $true
        $n.ShowBalloonTip(3000)
        Start-Sleep 4
        $n.Dispose()
    } catch {}
}

function Update-Colors($reason, $eventTime = (Get-Date)) {
    # Debounce 3 sec using event timestamp so queued burst events don't re-run after Show-Toast
    if (($eventTime - $global:LastRun).TotalSeconds -lt 3) { return }
    Write-Host "[$(Get-Date -Format T)] Wallpaper change ($reason) -> updating..." -ForegroundColor Cyan
    Start-Sleep -Milliseconds 800 # wait for Windows to finish writing file
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Extractor
    Show-Toast "Wallpaper colors updated in Discord!"
    $global:LastRun = Get-Date
}

# Run once at startup
Update-Colors "startup"
$global:LastRun = [DateTime]::MinValue # reset debounce after startup

# Watcher 1: TranscodedWallpaper file (main)
if (Test-Path $ThemesFolder) {
    $w1 = New-Object System.IO.FileSystemWatcher
    $w1.Path = $ThemesFolder
    $w1.Filter = "TranscodedWallpaper"
    $w1.NotifyFilter = [System.IO.NotifyFilters]::LastWrite -bor [System.IO.NotifyFilters]::Size -bor [System.IO.NotifyFilters]::FileName
    $w1.EnableRaisingEvents = $true

    Register-ObjectEvent $w1 Changed -Action { Update-Colors "TranscodedWallpaper" $Event.TimeGenerated } | Out-Null
    Register-ObjectEvent $w1 Created -Action { Update-Colors "TranscodedWallpaper" $Event.TimeGenerated } | Out-Null
    Register-ObjectEvent $w1 Renamed -Action { Update-Colors "TranscodedWallpaper" $Event.TimeGenerated } | Out-Null
}

# Watcher 2: CachedFiles folder (slideshow / spotlight) - only if folder exists
if (Test-Path $CachedFolder) {
    $w2 = New-Object System.IO.FileSystemWatcher
    $w2.Path = $CachedFolder
    $w2.Filter = "*.jpg"
    $w2.IncludeSubdirectories = $false
    $w2.NotifyFilter = [System.IO.NotifyFilters]::LastWrite -bor [System.IO.NotifyFilters]::FileName -bor [System.IO.NotifyFilters]::CreationTime
    $w2.EnableRaisingEvents = $true

    Register-ObjectEvent $w2 Changed -Action { Update-Colors "CachedFiles" $Event.TimeGenerated } | Out-Null
    Register-ObjectEvent $w2 Created -Action { Update-Colors "CachedFiles" $Event.TimeGenerated } | Out-Null
}

Write-Host "Watching $ThemesFolder ... keep this window open or run via Task Scheduler hidden." -ForegroundColor Green
# Keep alive forever
while ($true) { Start-Sleep 5 }