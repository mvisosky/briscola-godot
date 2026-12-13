<#
.SYNOPSIS
  Builds Briscola (Godot 4.7.2) for Windows (Local / Steam) and Android.

.EXAMPLE
  ./build.ps1 -Target Local
  ./build.ps1 -Target Steam
  ./build.ps1 -Target Android
  ./build.ps1 -Target All -RegenerateDecks
#>
param(
  [ValidateSet("Local", "Steam", "Android", "All")]
  [string]$Target = "Local",
  [string]$GodotPath = "F:\Godot_v4.7.2-stable_win64",
  [switch]$RegenerateDecks,
  [switch]$SkipTests,
  [switch]$AndroidDebug
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = $PSScriptRoot
$godotConsole = Join-Path $GodotPath "Godot_v4.7.2-stable_win64_console.exe"
if (-not (Test-Path $godotConsole)) {
  $godotConsole = Join-Path $GodotPath "Godot_v4.7.2-stable_win64.exe"
}
if (-not (Test-Path $godotConsole)) {
  throw "Godot 4.7.2 executable not found in '$GodotPath'"
}

if ($RegenerateDecks) {
  Write-Host "Regenerating programmatic card decks..."
  & $godotConsole --path $root res://tools/deck_generator.tscn
  if ($LASTEXITCODE -ne 0) { throw "Deck generation failed (exit code $LASTEXITCODE)" }
  & $godotConsole --headless --path $root --import --quit
  if ($LASTEXITCODE -ne 0) { throw "Asset re-import failed (exit code $LASTEXITCODE)" }
}

if (-not $SkipTests) {
  Write-Host "Running headless unit tests & audio synth checks..."
  & $godotConsole --headless --path $root --script res://tests/test_runner.gd -- --games=20
  if ($LASTEXITCODE -ne 0) { throw "Tests failed (exit code $LASTEXITCODE); build aborted." }
}

$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable"
if (-not (Test-Path $tplDir)) {
  Write-Warning "Godot 4.7.2.stable export templates not found at '$tplDir'."
  Write-Warning "Install them in Godot Editor via: Editor -> Manage Export Templates -> Download and Install,"
  Write-Warning "then re-run ./build.ps1 -Target $Target"
  exit 2
}

$releaseDir = Join-Path $root "release"
New-Item -ItemType Directory -Force $releaseDir | Out-Null

function Has-AndroidReleaseKeystore {
  $files = @(
    (Join-Path $root "export_presets.cfg"),
    (Join-Path $root ".godot\export_credentials.cfg")
  )
  foreach ($f in $files) {
    if (Test-Path $f) {
      $hit = Select-String -Path $f -Pattern '^\s*keystore/release\s*=\s*"([^"]+)"' -ErrorAction SilentlyContinue
      if ($hit) { return $true }
    }
  }
  return $false
}

function Export-Preset([string]$presetName, [string]$outFile, [switch]$DebugExport) {
  $parent = Split-Path -Parent $outFile
  if (Test-Path $parent) { Remove-Item -Recurse -Force $parent }
  New-Item -ItemType Directory -Force $parent | Out-Null
  $modeFlag = if ($DebugExport) { "--export-debug" } else { "--export-release" }
  Write-Host "Exporting preset '$presetName' ($modeFlag) -> $outFile"
  & $godotConsole --headless --path $root $modeFlag $presetName $outFile
  if ($LASTEXITCODE -ne 0) { throw "Export failed for '$presetName' (exit code $LASTEXITCODE)" }
}

if ($Target -eq "Local" -or $Target -eq "All") {
  $winDir = Join-Path $releaseDir "windows"
  $winExe = Join-Path $winDir "briscola.exe"
  Export-Preset "Windows Desktop" $winExe
  Copy-Item (Join-Path $root "README.md") $winDir
  $winZip = Join-Path $releaseDir "briscola-win64.zip"
  if (Test-Path $winZip) { Remove-Item -Force $winZip }
  [System.IO.Compression.ZipFile]::CreateFromDirectory($winDir, $winZip, "Optimal", $true)
  Write-Host "Built standalone Windows archive: $winZip"
}

if ($Target -eq "Steam" -or $Target -eq "All") {
  $steamDir = Join-Path $releaseDir "steam-depot"
  $steamExe = Join-Path $steamDir "briscola.exe"
  Export-Preset "Windows Desktop" $steamExe
  Copy-Item (Join-Path $root "README.md") $steamDir
  $vdfOut = Join-Path $releaseDir "steam-vdf"
  New-Item -ItemType Directory -Force $vdfOut | Out-Null
  Copy-Item (Join-Path $root "steam\app_build.vdf") $vdfOut
  Copy-Item (Join-Path $root "steam\depot_build.vdf") $vdfOut
  Write-Host "Staged Steam depot: $steamDir"
  Write-Host "SteamPipe VDFs: $vdfOut (see steam/README-STEAM.md)"
}

if ($Target -eq "Android" -or $Target -eq "All") {
  $apkFile = Join-Path $releaseDir "android\briscola.apk"
  if ($AndroidDebug -or -not (Has-AndroidReleaseKeystore)) {
    Write-Host "No Android release keystore configured (or -AndroidDebug specified); exporting APK signed with Godot's debug keystore for sideloading."
    Write-Host "For Play Store release builds, configure Keystore -> Release in Godot Editor (Project -> Export -> Android -> Keystore)."
    Export-Preset "Android" $apkFile -DebugExport
  } else {
    Export-Preset "Android" $apkFile
  }
  Write-Host "Built Android APK: $apkFile"
}
