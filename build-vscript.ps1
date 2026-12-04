# build-vscript.ps1
# Template build script for CS2 VScript projects.
# Compiles the script (.js) and its UI resources (.xml layout and .css style) with resourcecompiler.exe
# and copies the compiled files into the CS2 game folders. Prints the final full path of each file
# and waits for Enter before the window closes.
#
# Setting up a new project:
#   Change the defaults of -Addon, -ScriptName and -UiName below (or pass them on the command line).
#   The script expects these source files:
#     <ScriptName>.js
#     <UiName>.xml
#     <UiName>.css
#   References between your sources (such as the stylesheet include in the .xml) must use the same names.
#
# Usage (PowerShell), with the three source files next to this script:
#   .\build-vscript.ps1
#   .\build-vscript.ps1 -Addon "my_addon" -ScriptName "my_script" -UiName "my_hud"
#   .\build-vscript.ps1 -Cs2 "D:\SteamLibrary\steamapps\common\Counter-Strike Global Offensive"
#   .\build-vscript.ps1 -Src "C:\path\to\sources"
#   .\build-vscript.ps1 -NoPause        (skip the final "press Enter" prompt)
#
# If PowerShell blocks the script, run once:  Set-ExecutionPolicy -Scope Process Bypass

param(
    # --- Project settings (edit these for each new project) ---
    [string]$Addon      = "my_addon",     # folder name under content\csgo_addons
    [string]$ScriptName = "my_script",    # script source file name, without extension
    [string]$UiName     = "my_hud",       # layout and style file name, without extension

    # --- Environment settings ---
    [string]$Cs2 = "D:\SteamLibrary\steamapps\common\Counter-Strike Global Offensive",
    [string]$Src = $PSScriptRoot,
    [switch]$NoPause
)

$ErrorActionPreference = "Stop"
$final = @()

try {
    $rc          = Join-Path $Cs2 "game\bin\win64\resourcecompiler.exe"
    $contentRoot = Join-Path $Cs2 "content\csgo_addons\$Addon"
    $gameAddon   = Join-Path $Cs2 "game\csgo_addons\$Addon"
    $gameCsgo    = Join-Path $Cs2 "game\csgo"

    if (-not (Test-Path $rc)) { throw "resourcecompiler.exe not found at $rc (are the CS2 Workshop Tools installed?)" }
    if (-not (Test-Path $contentRoot)) { throw "Addon content folder not found: $contentRoot" }

    # Each entry: source file, content-relative path, compiled output (relative to the addon game folder),
    # destination folder under game\csgo. Add an entry here for each extra file your project needs.
    $items = @(
        @{ File = "$ScriptName.js"; Rel = "maps\scripts\$ScriptName.vjs";          Out = "maps\scripts\$ScriptName.vjs_c";          Dest = "cfg" },
        @{ File = "$UiName.xml";    Rel = "panorama\layout\custom_game\$UiName.xml"; Out = "panorama\layout\custom_game\$UiName.vxml_c"; Dest = "panorama\layout\custom_game" },
        @{ File = "$UiName.css";    Rel = "panorama\styles\custom_game\$UiName.css"; Out = "panorama\styles\custom_game\$UiName.vcss_c"; Dest = "panorama\styles\custom_game" }
    )

    # Check all sources up front, so a missing file does not leave a partial build
    foreach ($item in $items) {
        $srcFile = Join-Path $Src $item.File
        if (-not (Test-Path $srcFile)) { throw "Source file not found: $srcFile" }
    }

    foreach ($item in $items) {
        $srcFile = Join-Path $Src $item.File

        # 1. Copy the source into the addon content folder
        $contentFile = Join-Path $contentRoot $item.Rel
        New-Item -ItemType Directory -Force (Split-Path $contentFile) | Out-Null
        Copy-Item $srcFile $contentFile -Force

        # The compiler prefers .vjs over .js, so remove a stale .js copy of the script
        if ($item.File -like "*.js") {
            $stale = [System.IO.Path]::ChangeExtension($contentFile, ".js")
            if (Test-Path $stale) { Remove-Item $stale -Force }
        }

        # 2. Compile (forced)
        Write-Host "Compiling $($item.File) ..." -ForegroundColor Cyan
        $log = & $rc -f -v -i $contentFile 2>&1 | Out-String
        $failed = if ($log -match "(\d+) failed") { [int]$Matches[1] } else { 0 }
        if ($LASTEXITCODE -ne 0 -or $failed -gt 0 -or $log -match "ERROR") {
            Write-Host $log
            throw "Compile failed for $($item.File)"
        }

        # 3. Copy the compiled file into game\csgo
        $compiled = Join-Path $gameAddon $item.Out
        if (-not (Test-Path $compiled)) {
            Write-Host $log
            throw "Expected output not found: $compiled"
        }
        $destDir = Join-Path $gameCsgo $item.Dest
        New-Item -ItemType Directory -Force $destDir | Out-Null
        Copy-Item $compiled $destDir -Force

        $finalPath = (Resolve-Path (Join-Path $destDir (Split-Path $compiled -Leaf))).Path
        $final += $finalPath
        Write-Host "  OK  $($item.File)" -ForegroundColor Green
    }

    Write-Host ""
    Write-Host "Final file locations:" -ForegroundColor Yellow
    foreach ($p in $final) { Write-Host "  $p" }

    Write-Host ""
    Write-Host "Restart CS2 (a running game does not reload compiled files), then run:" -ForegroundColor Yellow
    Write-Host "  ent_create custom_hud_layout {`"layout`" `"panorama/layout/custom_game/$UiName.xml`" `"targetname`" `"$UiName`"}"
    Write-Host "  ent_create point_script {`"cs_script`" `"cfg/$ScriptName.vjs`"}"
}
catch {
    Write-Host ""
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    if ($final.Count -gt 0) {
        Write-Host "Files copied before the error:" -ForegroundColor Yellow
        foreach ($p in $final) { Write-Host "  $p" }
    }
}
finally {
    if (-not $NoPause) {
        Write-Host ""
        Read-Host "Press Enter to close this window"
    }
}
