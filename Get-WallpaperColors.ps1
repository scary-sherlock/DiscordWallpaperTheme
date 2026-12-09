# ============================================================
# Get-WallpaperColors.ps1
# Reads Windows 11 wallpaper, extracts 3 Material-You-like
# colors, writes Vencord wallpaper-colors.css
# No dependencies - uses built-in .NET System.Drawing
# ============================================================
param(
    [string]$OutputCss = "$env:APPDATA\Vencord\themes\wallpaper-colors.css"
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = "Stop"

# ---------- Helpers ----------
function Convert-ColorToHex($c) {
    return ("#{0:X2}{1:X2}{2:X2}" -f $c.R, $c.G, $c.B)
}
function Convert-HexToRgb($hex) {
    $hex = $hex.TrimStart('#')
    return @([Convert]::ToInt32($hex.Substring(0,2),16),
             [Convert]::ToInt32($hex.Substring(2,2),16),
             [Convert]::ToInt32($hex.Substring(4,2),16))
}
# Mix two hex colors. $weight = 0..1 amount of $hex1
function Mix-Hex($hex1, $hex2, $weight) {
    $a = Convert-HexToRgb $hex1; $b = Convert-HexToRgb $hex2
    $r = [math]::Min(255,[math]::Max(0,[int]([math]::Round($a[0]*$weight + $b[0]*(1-$weight)))))
    $g = [math]::Min(255,[math]::Max(0,[int]([math]::Round($a[1]*$weight + $b[1]*(1-$weight)))))
    $bl= [math]::Min(255,[math]::Max(0,[int]([math]::Round($a[2]*$weight + $b[2]*(1-$weight)))))
    return ("#{0:X2}{1:X2}{2:X2}" -f $r,$g,$bl)
}
# Boost saturation and lift dark colors proportionally so wallpaper hues pop on AMOLED black
function Enhance-AccentHex($hex, $factor=1.65, $minLum=112) {
    $rgb = Convert-HexToRgb $hex
    $r = [double]$rgb[0]; $g = [double]$rgb[1]; $b = [double]$rgb[2]
    $lum = 0.2126*$r + 0.7152*$g + 0.0722*$b
    if ($lum -gt 1 -and $lum -lt $minLum) {
        $scale = $minLum / $lum
        $r = [math]::Min(255, $r * $scale)
        $g = [math]::Min(255, $g * $scale)
        $b = [math]::Min(255, $b * $scale)
    }
    $gray = ($r + $g + $b) / 3
    $ri = [math]::Min(255,[math]::Max(0,[int][math]::Round($gray + ($r - $gray) * $factor)))
    $gi = [math]::Min(255,[math]::Max(0,[int][math]::Round($gray + ($g - $gray) * $factor)))
    $bi = [math]::Min(255,[math]::Max(0,[int][math]::Round($gray + ($b - $gray) * $factor)))
    $out = ("#{0:X2}{1:X2}{2:X2}" -f $ri,$gi,$bi)
    $outLum = 0.2126*$ri + 0.7152*$gi + 0.0722*$bi
    if ($outLum -lt $minLum) {
        $w = [math]::Min(0.65, ($minLum - $outLum) / [math]::Max(1, 255 - $outLum))
        $out = Mix-Hex "#FFFFFF" $out $w
    }
    return $out
}
function Get-HueDistance($h1, $h2) {
    $d = [math]::Abs($h1 - $h2)
    return [math]::Min($d, 360 - $d)
}
function Get-OnColor($hex) {
    $rgb = Convert-HexToRgb $hex
    # Luminance: >140 = light color -> black text, else white
    $lum = 0.2126*$rgb[0]+0.7152*$rgb[1]+0.0722*$rgb[2]
    if ($lum -gt 140) { return "#000000" } else { return "#FFFFFF" }
}
function Get-WallpaperPath {
    # 1. Try Registry
    try {
        $reg = (Get-ItemProperty "HKCU:\Control Panel\Desktop" -Name WallPaper -ErrorAction Stop).WallPaper
        if ($reg -and (Test-Path $reg)) { return $reg }
    } catch {}
    # 2. TranscodedWallpaper (Windows 11 current, no extension)
    $trans = "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper"
    if (Test-Path $trans) { return $trans }
    # 3. CachedFiles latest jpg (fallback for slideshow/spotlight)
    $cached = "$env:APPDATA\Microsoft\Windows\Themes\CachedFiles"
    if (Test-Path $cached) {
        $latest = Get-ChildItem $cached -Filter *.jpg -ErrorAction SilentlyContinue |
                  Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latest) { return $latest.FullName }
    }
    return $null
}

# ---------- Fallback palette if extraction fails ----------
$fbPrimary="#7C4DFF"; $fbSecondary="#00E5FF"; $fbTertiary="#FF4081"
$hexPrimary=$fbPrimary; $hexSecondary=$fbSecondary; $hexTertiary=$fbTertiary
$wallPath = $null

try {
    $wallPath = Get-WallpaperPath
    if (-not $wallPath) { throw "Wallpaper not found" }

    Write-Host "Wallpaper: $wallPath" -ForegroundColor Cyan

    # Copy to temp because TranscodedWallpaper is locked / no extension (retry briefly if Explorer is writing)
    $temp = Join-Path $env:TEMP "vencord_wall.jpg"
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Copy-Item $wallPath $temp -Force -ErrorAction Stop
            break
        } catch {
            if ($attempt -eq 3) { throw }
            Start-Sleep -Milliseconds 250
        }
    }

    $orig = $null; $thumb = $null
    $vividBuckets = @{}; $midBuckets = @{}; $allBuckets = @{}
    try {
        $orig = [System.Drawing.Bitmap]::FromFile($temp)
        # Resample to 64x64 for speed without relying on embedded EXIF thumbnails
        $thumb = New-Object System.Drawing.Bitmap($orig, 64, 64)

        # Bucket pixels by hue (12 buckets of 30 degrees), preferring vivid focal colors
        for ($x=0; $x -lt $thumb.Width; $x+=2) {
            for ($y=0; $y -lt $thumb.Height; $y+=2) {
                $px = $thumb.GetPixel($x,$y)
                $bri = $px.GetBrightness()
                # Skip near-black / near-white (AMOLED theme already black/white)
                if ($bri -lt 0.08 -or $bri -gt 0.94) { continue }
                $idx = [int][math]::Floor($px.GetHue()/30) % 12
                $sat = $px.GetSaturation()
                if (-not $allBuckets.ContainsKey($idx)) { $allBuckets[$idx]=@() }
                $allBuckets[$idx] += $px
                if ($sat -ge 0.12) {
                    if (-not $midBuckets.ContainsKey($idx)) { $midBuckets[$idx]=@() }
                    $midBuckets[$idx] += $px
                }
                if ($sat -ge 0.24) {
                    if (-not $vividBuckets.ContainsKey($idx)) { $vividBuckets[$idx]=@() }
                    $vividBuckets[$idx] += $px
                }
            }
        }
    } finally {
        if ($thumb) { $thumb.Dispose() }
        if ($orig) { $orig.Dispose() }
        Remove-Item $temp -Force -ErrorAction SilentlyContinue
    }

    $buckets = if ($vividBuckets.Count -ge 2) {
        $vividBuckets
    } elseif ($vividBuckets.Count -eq 1 -and $midBuckets.Count -gt 1) {
        # Keep vivid bucket for primary hue and supplement missing hues from mid-sat
        foreach ($k in $midBuckets.Keys) { if (-not $vividBuckets.ContainsKey($k)) { $vividBuckets[$k] = $midBuckets[$k] } }
        $vividBuckets
    } elseif ($midBuckets.Count -gt 0) {
        $midBuckets
    } else {
        $allBuckets
    }
    if ($buckets.Count -eq 0) { throw "No colors found" }

    # Score each bucket strongly favoring vivid focal colors over dull backgrounds
    $scored = @()
    foreach ($k in $buckets.Keys) {
        $colors = $buckets[$k]
        $avgR=[int](($colors|Measure-Object -Property R -Average).Average)
        $avgG=[int](($colors|Measure-Object -Property G -Average).Average)
        $avgB=[int](($colors|Measure-Object -Property B -Average).Average)
        $avg = [System.Drawing.Color]::FromArgb($avgR,$avgG,$avgB)
        $sat=$avg.GetSaturation(); $br=$avg.GetBrightness()
        $vibr = $sat * (1-[math]::Abs($br-0.55)) # prefer mid-bright saturated
        $score = $colors.Count * (0.12 + $vibr * 2.2)
        $scored += [PSCustomObject]@{Hue=$avg.GetHue(); Sat=$sat; Color=$avg; Score=$score}
    }
    $sorted = $scored | Sort-Object Score -Descending

    # Pick 3 with circular hue distance >35deg for distinct M3 roles
    $primary=$sorted[0]
    $secondary=$sorted | Where-Object { (Get-HueDistance $_.Hue $primary.Hue) -gt 35 } | Select-Object -First 1
    if (-not $secondary -and $sorted.Count -gt 1) { $secondary=$sorted[1] }
    $tertiary=$sorted | Where-Object {
        (Get-HueDistance $_.Hue $primary.Hue) -gt 35 -and (Get-HueDistance $_.Hue $secondary.Hue) -gt 25
    } | Select-Object -First 1
    if (-not $tertiary -and $sorted.Count -gt 2) { $tertiary=$sorted[2] }
    if (-not $secondary) { $secondary=$primary }
    if (-not $tertiary) { $tertiary=$secondary }

    $hexPrimary = Enhance-AccentHex (Convert-ColorToHex $primary.Color) 1.75 112
    $hexSecondary = Enhance-AccentHex (Convert-ColorToHex $secondary.Color) 1.65 120
    $hexTertiary = Enhance-AccentHex (Convert-ColorToHex $tertiary.Color) 1.65 110

    Write-Host "Primary $hexPrimary / Secondary $hexSecondary / Tertiary $hexTertiary" -ForegroundColor Green
}
catch {
    Write-Warning "Extraction failed ($_) - using fallback neon palette."
    $wallPath = "FALLBACK"
}

# ---------- Generate M3 tonal containers ----------
$onP = Get-OnColor $hexPrimary; $onS = Get-OnColor $hexSecondary; $onT = Get-OnColor $hexTertiary
# Containers = dark mix for AMOLED (45% color + 55% dark tint)
$pc = Mix-Hex $hexPrimary "#1A1A22" 0.45
$sc = Mix-Hex $hexSecondary "#1A1A22" 0.45
$tc = Mix-Hex $hexTertiary "#1A1A22" 0.45
# On-container = light mix (82% white + 18% color) for readability
$opc = Mix-Hex "#FFFFFF" $hexPrimary 0.82
$osc = Mix-Hex "#FFFFFF" $hexSecondary 0.82
$otc = Mix-Hex "#FFFFFF" $hexTertiary 0.82
# Surface variants, text & outlines tinted with primary
$surfVar = Mix-Hex $hexPrimary "#101014" 0.14
$onSurf = Mix-Hex $hexPrimary "#F2F2F5" 0.06
$onSurfVar = Mix-Hex $hexPrimary "#CACAD6" 0.12
$outline = Mix-Hex "#5A5A68" $hexPrimary 0.72
$outlineVar = Mix-Hex $hexPrimary "#22222A" 0.24
# Semantic status hues harmonized with the wallpaper palette
$wallErr = Mix-Hex $hexTertiary "#FF5252" 0.18
$onErr = Get-OnColor $wallErr
$wallPos = Mix-Hex $hexSecondary "#00E676" 0.22
$onPos = Get-OnColor $wallPos
$wallWarn = Mix-Hex $hexPrimary "#FFD740" 0.22

function Get-RgbStr($hex){ $r=Convert-HexToRgb $hex; return "$($r[0]),$($r[1]),$($r[2])" }
$rgbP=Get-RgbStr $hexPrimary; $rgbS=Get-RgbStr $hexSecondary; $rgbT=Get-RgbStr $hexTertiary; $rgbErr=Get-RgbStr $wallErr

$css = @"
/* AUTO-GENERATED by Get-WallpaperColors.ps1 - Do not edit manually */
/* Source: $wallPath */
/* Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss") */
:root {
  --wall-primary: $hexPrimary;
  --wall-primary-rgb: $rgbP;
  --wall-on-primary: $onP;
  --wall-primary-container: $pc;
  --wall-on-primary-container: $opc;

  --wall-secondary: $hexSecondary;
  --wall-secondary-rgb: $rgbS;
  --wall-on-secondary: $onS;
  --wall-secondary-container: $sc;
  --wall-on-secondary-container: $osc;

  --wall-tertiary: $hexTertiary;
  --wall-tertiary-rgb: $rgbT;
  --wall-on-tertiary: $onT;
  --wall-tertiary-container: $tc;
  --wall-on-tertiary-container: $otc;

  --wall-surface: #000000;
  --wall-surface-variant: $surfVar;
  --wall-on-surface: $onSurf;
  --wall-on-surface-variant: $onSurfVar;
  --wall-outline: $outline;
  --wall-outline-variant: $outlineVar;
  --wall-error: $wallErr;
  --wall-error-rgb: $rgbErr;
  --wall-on-error: $onErr;
  --wall-positive: $wallPos;
  --wall-on-positive: $onPos;
  --wall-warning: $wallWarn;

  --wall-gradient: linear-gradient(135deg, $hexPrimary, $hexSecondary, $hexTertiary);
}
"@

# Ensure folder exists and write UTF-8 without BOM
$outDir = Split-Path $OutputCss
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($OutputCss, $css, $utf8NoBom)
Write-Host "Wrote $OutputCss" -ForegroundColor Yellow

# Bust Chromium's @import cache in sibling theme file so Vencord live-reloads colors automatically
$themeCss = Join-Path $outDir "amoled-gaming-material.theme.css"
if (Test-Path $themeCss) {
    $ver = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $themeText = [System.IO.File]::ReadAllText($themeCss, $utf8NoBom)
    $updated = [regex]::Replace(
        $themeText,
        '@import\s+url\(["'']wallpaper-colors\.css(?:\?v=\d+)?["'']\);',
        "@import url(`"wallpaper-colors.css?v=$ver`");"
    )
    if ($updated -ne $themeText) {
        [System.IO.File]::WriteAllText($themeCss, $updated, $utf8NoBom)
        Write-Host "Updated theme import (?v=$ver)" -ForegroundColor Cyan
    }
}