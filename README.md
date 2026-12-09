<div align="center">

# Discord Wallpaper Theme

**Dynamic Material You + Pure `#000000` Super AMOLED Discord theme synced automatically to your Windows 11 wallpaper.**

[![Windows 11](https://img.shields.io/badge/Windows-11-0078D4?style=for-the-badge&logo=windows11&logoColor=white)](#)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=for-the-badge&logo=powershell&logoColor=white)](#)
[![Vencord](https://img.shields.io/badge/Client-Vencord-5865F2?style=for-the-badge&logo=discord&logoColor=white)](#)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-00E676?style=for-the-badge)](#)

*Zero third-party binaries. Built-in .NET `System.Drawing` extraction. Automatic live Vencord reload.*

</div>

---

## Highlights

- **Automatic Wallpaper Sync** — Watches Windows `TranscodedWallpaper` and `CachedFiles` via `.NET FileSystemWatcher` and updates Discord the moment your wallpaper or slideshow changes.
- **Live Vencord Cache-Busting** — Writes `%APPDATA%\Vencord\themes\wallpaper-colors.css` and bumps `?v=<timestamp>` on `@import url("wallpaper-colors.css?v=...")` so Vencord hot-reloads the new palette automatically without pressing `Ctrl+R`.
- **Material You 3-Role Extraction** — Samples your wallpaper (`64x64` resample), buckets pixels by circular hue, prioritizes vivid focal colors (with monochrome fallback), lifts dark accents proportionally for AMOLED legibility, and derives tonal containers and contrast-safe `--wall-on-*` text colors.
- **Full Theme Coverage (No Leftover Blurple)** — Derives `--wall-surface-variant`, `--wall-outline*`, `--wall-error`, `--wall-positive`, and `--wall-warning` alongside Discord Classic & Visual Refresh tokens (`--text-brand`, `--brand-260`..`--brand-700`, `--button-filled-brand-*`, `--checkbox-background-checked`).
- **True `#000000` AMOLED Bento UI** — Floating Bento panels, animated RGB wallpaper-gradient top strip, frosted glass popouts, and `:where(:root)` fallback tokens so extracted colors always win in the CSS cascade.
- **Zero Dependencies & Silent Background Service** — Uses built-in Windows PowerShell and `.NET` assemblies (`System.Drawing`, `System.Windows.Forms`), installed once as a hidden `AtLogOn` Task Scheduler job (`DiscordWallpaperThemeWatcher`).

---

## How It Works

```mermaid
flowchart LR
    W["Windows 11 Wallpaper<br/>(Registry / TranscodedWallpaper / CachedFiles)"] -->|FileSystemWatcher| B["Start-WallpaperWatcher.ps1<br/>(Debounced event listener)"]
    B -->|Runs| C["Get-WallpaperColors.ps1<br/>(64x64 hue-bucket sampler)"]
    C -->|Writes BOM-free CSS| D["wallpaper-colors.css<br/>(:root Material You tokens)"]
    C -->|Updates ?v= cache-buster| E["amoled-gaming-material.theme.css<br/>(@import + AMOLED Bento UI)"]
    D --> F["Vencord File Watcher<br/>(Live reload in Discord)"]
    E --> F
```

---

## Project Structure

| File | Role |
| :--- | :--- |
| [`Get-WallpaperColors.ps1`](Get-WallpaperColors.ps1) | Locates active Windows wallpaper, extracts 3 distinct Material You accent hues, generates tonal/semantic CSS variables in `wallpaper-colors.css`, and updates the `?v=` query parameter in the theme file. |
| [`Start-WallpaperWatcher.ps1`](Start-WallpaperWatcher.ps1) | Runs an initial extraction, watches `TranscodedWallpaper` and `CachedFiles` with burst-safe debouncing (`$Event.TimeGenerated`), and shows a Windows balloon notification on updates. |
| [`Install-WallpaperThemeTask.ps1`](Install-WallpaperThemeTask.ps1) | Installs [`themes/amoled-gaming-material.theme.css`](themes/amoled-gaming-material.theme.css) to Vencord if missing, runs an initial extraction, registers the unlimited-runtime `AtLogOn` Scheduled Task `DiscordWallpaperThemeWatcher`, and starts the watcher hidden. |
| [`themes/amoled-gaming-material.theme.css`](themes/amoled-gaming-material.theme.css) | Pure `#000000` AMOLED Material You Gaming theme for Vencord (Classic + Visual Refresh compatible) with `:where(:root)` fallback neon palette. |

---

## Quick Start

### 1. Clone & Install

```powershell
git clone https://github.com/scary-sherlock/DiscordWallpaperTheme.git
cd DiscordWallpaperTheme
powershell -ExecutionPolicy Bypass -File .\Install-WallpaperThemeTask.ps1
```

What the installer does automatically:
1. Copies `themes\amoled-gaming-material.theme.css` into `%APPDATA%\Vencord\themes\` (if not already present) and cleans any legacy `file:///` imports.
2. Runs `Get-WallpaperColors.ps1` once to generate `%APPDATA%\Vencord\themes\wallpaper-colors.css`.
3. Registers the hidden logon Scheduled Task `DiscordWallpaperThemeWatcher` (`ExecutionTimeLimit = PT0S`).
4. Stops any older watcher process and starts the background watcher immediately.

### 2. Enable the Theme in Discord (Vencord)

1. Open **Discord Settings → Vencord → Themes → Local Themes**.
2. Enable **AMOLED Gaming Material You** (`amoled-gaming-material.theme.css`).
3. Change your Windows wallpaper — Discord updates automatically!

---

## Generated CSS Tokens

`Get-WallpaperColors.ps1` writes these CSS custom properties to `%APPDATA%\Vencord\themes\wallpaper-colors.css`:

| Token Group | Variables |
| :--- | :--- |
| **Primary** | `--wall-primary`, `--wall-primary-rgb`, `--wall-on-primary`, `--wall-primary-container`, `--wall-on-primary-container` |
| **Secondary** | `--wall-secondary`, `--wall-secondary-rgb`, `--wall-on-secondary`, `--wall-secondary-container`, `--wall-on-secondary-container` |
| **Tertiary** | `--wall-tertiary`, `--wall-tertiary-rgb`, `--wall-on-tertiary`, `--wall-tertiary-container`, `--wall-on-tertiary-container` |
| **Surfaces & Outlines** | `--wall-surface` (`#000000`), `--wall-surface-variant`, `--wall-on-surface`, `--wall-on-surface-variant`, `--wall-outline`, `--wall-outline-variant` |
| **Harmonized Status** | `--wall-error`, `--wall-error-rgb`, `--wall-on-error`, `--wall-positive`, `--wall-on-positive`, `--wall-warning` |
| **Gradient** | `--wall-gradient` (`135deg` across primary, secondary, tertiary) |

---

## Customization

Edit the quick-customization variables near the top of `%APPDATA%\Vencord\themes\amoled-gaming-material.theme.css`:

```css
:root {
  --m3-gap: 8px;                 /* Spacing between Bento panels */
  --m3-blur: 22px;               /* Frosted glass blur radius */
  --m3-rgb-line-height: 3px;     /* Top RGB wallpaper strip (set 0px to hide) */
  --m3-spotlight-opacity: 16%;   /* Ambient top glow in sidebar and chat */
}
```

---

## Manual Usage & Uninstall

Run a one-off color extraction manually:

```powershell
powershell -ExecutionPolicy Bypass -File .\Get-WallpaperColors.ps1
```

Remove the background Scheduled Task:

```powershell
Stop-ScheduledTask -TaskName DiscordWallpaperThemeWatcher -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName DiscordWallpaperThemeWatcher -Confirm:$false
```
