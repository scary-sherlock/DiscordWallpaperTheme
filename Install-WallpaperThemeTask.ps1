# ============================================================
# Install-WallpaperThemeTask.ps1
# 1. Fixes @import path in theme.css to your username
# 2. Runs extractor once
# 3. Creates Scheduled Task to run watcher on login (hidden)
# 4. Starts watcher now
# To uninstall: Unregister-ScheduledTask -TaskName DiscordWallpaperThemeWatcher
# ============================================================
$TaskName = "DiscordWallpaperThemeWatcher"
$ScriptDir = $PSScriptRoot
if (-not $ScriptDir) { $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path }

$ThemeFile = "$env:APPDATA\Vencord\themes\amoled-gaming-material.theme.css"
$BundledTheme = Join-Path $ScriptDir "themes\amoled-gaming-material.theme.css"
$Watcher = Join-Path $ScriptDir "Start-WallpaperWatcher.ps1"
$Extractor = Join-Path $ScriptDir "Get-WallpaperColors.ps1"

Write-Host "1/4 Checking theme @import..." -ForegroundColor Cyan
if (-not (Test-Path $ThemeFile) -and (Test-Path $BundledTheme)) {
    New-Item -ItemType Directory -Path (Split-Path $ThemeFile) -Force | Out-Null
    Copy-Item $BundledTheme $ThemeFile -Force
    Write-Host "  Installed bundled theme to $ThemeFile" -ForegroundColor Green
}
if (Test-Path $ThemeFile) {
    # Remove any blocked file:/// import and ensure UTF-8 without BOM
    $content = Get-Content $ThemeFile -Raw
    $content = $content -replace '(?m)^\s*@import\s+url\(["'']file:///[^"''\)]+/wallpaper-colors\.css["'']\);\s*\r?\n?', ''
    [System.IO.File]::WriteAllText($ThemeFile, $content, [System.Text.UTF8Encoding]::new($false))
    Write-Host "  Checked $ThemeFile" -ForegroundColor Green
} else {
    Write-Warning "Theme file not found at $ThemeFile - did you save step 1?"
}

Write-Host "2/4 Running extractor once..." -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Extractor

Write-Host "3/4 Creating Scheduled Task '$TaskName' on logon..." -ForegroundColor Cyan
$actionArg = "-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File `"$Watcher`""
try {
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $actionArg
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Description "Auto-update Discord Vencord theme colors from wallpaper" -Force | Out-Null
    Write-Host "  Task created!" -ForegroundColor Green
} catch {
    Write-Warning "New-ScheduledTask failed, trying schtasks.exe: $_"
    schtasks /create /tn $TaskName /tr "powershell.exe $actionArg" /sc onlogon /f
}

Write-Host "4/4 Starting watcher now (hidden)..." -ForegroundColor Cyan
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match '-File\s+["'']?[^"'']*Start-WallpaperWatcher\.ps1' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
try {
    Start-ScheduledTask -TaskName $TaskName -ErrorAction Stop
} catch {
    Start-Process powershell.exe -ArgumentList "-WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File `"$Watcher`"" -WindowStyle Hidden
}
Start-Sleep 2
Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue | Format-Table TaskName, State | Out-String | Write-Host

Write-Host "`nDone! Change your wallpaper to test - Discord should auto-update (Ctrl+R if needed)." -ForegroundColor Yellow
Write-Host "To verify: Task Scheduler > Task Scheduler Library > $TaskName should be Ready/Running" -ForegroundColor Gray