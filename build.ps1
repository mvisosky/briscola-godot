<#
.SYNOPSIS
  Builds Briscola (Godot 4.7.2) for Windows (Local / Steam) and Android (APK / Play Store bundle).

.DESCRIPTION
  Android has two export presets:
    "Android"            -> APK, for emulators and sideloading   (-Target Android)
    "Android Play Store" -> AAB, for upload to Play Console      (-Target AndroidBundle)

  Release signing is taken from keystore.properties in the project root when it exists
  (storeFile, storePassword, keyAlias, keyPassword - the usual Android layout; the file is
  git-ignored), otherwise from the keystore configured on the preset in Godot.
  Without either, the APK falls back to Godot's debug keystore; the bundle refuses to build,
  because Play Console only accepts a release-signed bundle.

  Firebase Crashlytics + Analytics:
    google-services.test.json  -> used by default for -Target Android (emulator / sideload)
    google-services.prod.json  -> required by default for -Target AndroidBundle (Play Console)
    Override either with -FirebaseEnv test | prod.

.EXAMPLE
  ./build.ps1 -Target Local
  ./build.ps1 -Target Steam
  ./build.ps1 -Target Android
  ./build.ps1 -Target Android -AndroidDebug
  ./build.ps1 -Target Android -FirebaseEnv prod
  ./build.ps1 -Target AndroidBundle
  ./build.ps1 -Target All -RegenerateDecks
#>
param(
  [ValidateSet("Local", "Steam", "Android", "AndroidBundle", "All")]
  [string]$Target = "Local",
  [string]$GodotPath = "F:\Godot_v4.7.2-stable_win64",
  [ValidateSet("", "test", "prod")]
  [string]$FirebaseEnv = "",
  [switch]$RegenerateDecks,
  [switch]$SkipTests,
  [switch]$AndroidDebug
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = $PSScriptRoot
$androidApkPreset = "Android"
$androidBundlePreset = "Android Play Store"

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

# Index N of the [preset.N] section whose name is $presetName, or $null.
function Get-PresetIndex([string]$presetName) {
  $cur = $null
  foreach ($line in Get-Content (Join-Path $root "export_presets.cfg")) {
    if ($line -match '^\[preset\.(\d+)\]$') { $cur = $Matches[1] }
    elseif ($null -ne $cur -and $line -eq "name=`"$presetName`"") { return $cur }
  }
  return $null
}

# Raw value of one option in a preset's [preset.N.options] section, or $null.
function Get-PresetOption([string]$presetName, [string]$option) {
  $idx = Get-PresetIndex $presetName
  if ($null -eq $idx) { return $null }
  $inSection = $false
  foreach ($line in Get-Content (Join-Path $root "export_presets.cfg")) {
    if ($line -match '^\[(.+)\]$') { $inSection = ($Matches[1] -eq "preset.$idx.options") }
    elseif ($inSection -and $line.StartsWith("$option=")) { return $line.Substring($option.Length + 1) }
  }
  return $null
}

# Release signing from keystore.properties, as the environment variables Godot's Android
# exporter reads. Returns $null when the file is missing or incomplete. Values are never printed.
function Get-KeystorePropertiesSigning {
  $file = Join-Path $root "keystore.properties"
  if (-not (Test-Path $file)) { return $null }
  $props = @{}
  foreach ($line in Get-Content $file) {
    if ($line -match '^\s*([^#!=\s][^=]*?)\s*=\s*(.*?)\s*$') { $props[$Matches[1]] = $Matches[2] }
  }
  foreach ($key in "storeFile", "storePassword", "keyAlias") {
    if (-not $props[$key]) {
      Write-Warning "keystore.properties has no '$key'; ignoring the file."
      return $null
    }
  }
  $store = $props["storeFile"]
  if (-not [System.IO.Path]::IsPathRooted($store)) { $store = Join-Path $root $store }
  if (-not (Test-Path $store)) {
    Write-Warning "keystore.properties: storeFile '$($props["storeFile"])' was not found; ignoring the file."
    return $null
  }
  if ($props["keyPassword"] -and $props["keyPassword"] -ne $props["storePassword"]) {
    Write-Warning "keystore.properties: keyPassword differs from storePassword. Godot signs with one password and will use storePassword."
  }
  return @{
    GODOT_ANDROID_KEYSTORE_RELEASE_PATH     = (Resolve-Path $store).Path
    GODOT_ANDROID_KEYSTORE_RELEASE_USER     = $props["keyAlias"]
    GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $props["storePassword"]
  }
}

# True when the preset itself (as configured in Godot) holds a complete release keystore:
# path, user and password. Godot keeps these in .godot/export_credentials.cfg.
function Test-PresetReleaseKeystore([string]$presetName) {
  $idx = Get-PresetIndex $presetName
  if ($null -eq $idx) { return $false }
  $found = @{}
  foreach ($file in (Join-Path $root "export_presets.cfg"), (Join-Path $root ".godot\export_credentials.cfg")) {
    if (-not (Test-Path $file)) { continue }
    $inSection = $false
    foreach ($line in Get-Content $file) {
      if ($line -match '^\[(.+)\]$') { $inSection = ($Matches[1] -eq "preset.$idx.options") }
      elseif ($inSection -and $line -match '^keystore/(release|release_user|release_password)=".+"$') { $found[$Matches[1]] = $true }
    }
  }
  return ($found.Count -eq 3)
}

# How a preset can be release-signed: @{ Source; Env } or $null when it cannot.
function Get-AndroidReleaseSigning([string]$presetName) {
  $fromFile = Get-KeystorePropertiesSigning
  if ($fromFile) { return @{ Source = "keystore.properties"; Env = $fromFile } }
  if (Test-PresetReleaseKeystore $presetName) { return @{ Source = "the '$presetName' preset's keystore settings"; Env = @{} } }
  return $null
}

function Export-Preset([string]$presetName, [string]$outFile, [switch]$DebugExport, [hashtable]$EnvVars = @{}, [string[]]$ExtraArgs = @()) {
  $parent = Split-Path -Parent $outFile
  if (Test-Path $parent) { Remove-Item -Recurse -Force $parent }
  New-Item -ItemType Directory -Force $parent | Out-Null
  $modeFlag = if ($DebugExport) { "--export-debug" } else { "--export-release" }
  Write-Host "Exporting preset '$presetName' ($modeFlag) -> $outFile"
  # Apply the extra environment for this export only, then put back whatever was there before.
  $saved = @{}
  foreach ($name in $EnvVars.Keys) {
    $saved[$name] = [Environment]::GetEnvironmentVariable($name)
    Set-Item -Path "Env:$name" -Value $EnvVars[$name]
  }
  try {
    & $godotConsole --headless --path $root @ExtraArgs $modeFlag $presetName $outFile
    $exitCode = $LASTEXITCODE
  } finally {
    foreach ($name in $EnvVars.Keys) {
      if ($null -eq $saved[$name]) { Remove-Item -Path "Env:$name" -ErrorAction SilentlyContinue }
      else { Set-Item -Path "Env:$name" -Value $saved[$name] }
    }
  }
  if ($exitCode -ne 0) { throw "Export failed for '$presetName' (exit code $exitCode)" }
  if (-not (Test-Path $outFile)) { throw "Export of '$presetName' reported success but '$outFile' was not created." }
}

# Environment for the Gradle-based Android exports. Without it the export call never returns:
# Gradle leaves a daemon running after the build (idle for hours), and Godot's console launcher
# waits for every process the export started. Running Gradle and the Kotlin compiler without
# daemons means nothing outlives the build.
function Get-AndroidExportEnv([hashtable]$signingEnv = @{}) {
  $gradleOpts = "-Dorg.gradle.daemon=false -Dkotlin.compiler.execution.strategy=in-process"
  if ($env:GRADLE_OPTS) { $gradleOpts = "$($env:GRADLE_OPTS) $gradleOpts" }
  $vars = @{ GRADLE_OPTS = $gradleOpts }
  foreach ($name in $signingEnv.Keys) { $vars[$name] = $signingEnv[$name] }
  return $vars
}

# The Gradle build template under android/ is git-ignored (Godot generates it from its export
# templates), so a fresh clone does not have it. Install it from Godot's android_source.zip
# before applying the Firebase overlay; an existing template is never overwritten.
function Initialize-AndroidBuildTemplate {
  $androidBuildDir = Join-Path $root "android\build"
  if (Test-Path (Join-Path $androidBuildDir "build.gradle")) { return }
  $androidSourceZip = Join-Path $tplDir "android_source.zip"
  if (-not (Test-Path $androidSourceZip)) {
    throw "Android build template not found under android/ and '$androidSourceZip' is missing."
  }
  Write-Host "Installing Android build template into android/build/..."
  New-Item -ItemType Directory -Force $androidBuildDir | Out-Null
  [System.IO.Compression.ZipFile]::ExtractToDirectory($androidSourceZip, $androidBuildDir)
  Set-Content -Path (Join-Path $root "android\.build_version") -Value "4.7.2.stable" -NoNewline -Encoding ASCII
}

function Resolve-FirebaseEnv([string]$defaultEnv) {
  if (-not [string]::IsNullOrEmpty($FirebaseEnv)) { return $FirebaseEnv }
  return $defaultEnv
}

function Apply-FirebaseAndroidOverlay([string]$envName, [switch]$RequireConfig) {
  $overlayScript = Join-Path $root "tools\android_firebase\apply_overlay.ps1"
  if (Test-Path $overlayScript) {
    & $overlayScript -ProjectRoot $root -FirebaseEnv $envName -RequireConfig:$RequireConfig
  }
}

function Apply-AndroidLocalesConfig {
  $localesScript = Join-Path $root "tools\i18n\apply_android_locales.ps1"
  if (Test-Path $localesScript) {
    & $localesScript -ProjectRoot $root
  }
}

# The two Android presets describe the same app; warn when their identity or version drift apart.
function Test-AndroidPresetsInSync {
  foreach ($option in "package/unique_name", "version/code", "version/name") {
    $apkValue = Get-PresetOption $androidApkPreset $option
    $bundleValue = Get-PresetOption $androidBundlePreset $option
    if ($apkValue -ne $bundleValue) {
      Write-Warning "Android presets differ on $option`: '$androidApkPreset' has $apkValue, '$androidBundlePreset' has $bundleValue."
    }
  }
}

function Export-AndroidApk {
  $apkFile = Join-Path $releaseDir "android\briscola.apk"
  $fbEnv = Resolve-FirebaseEnv "test"
  $requireFb = -not [string]::IsNullOrEmpty($FirebaseEnv)
  Initialize-AndroidBuildTemplate
  Apply-AndroidLocalesConfig
  Apply-FirebaseAndroidOverlay $fbEnv -RequireConfig:$requireFb
  $signing = Get-AndroidReleaseSigning $androidApkPreset
  if ($AndroidDebug -or -not $signing) {
    Write-Host "No Android release keystore configured (or -AndroidDebug specified); exporting APK signed with Godot's debug keystore for sideloading."
    Write-Host "For release-signed builds, add keystore.properties or configure Keystore -> Release in Godot Editor (Project -> Export -> Android -> Keystore)."
    Export-Preset $androidApkPreset $apkFile -DebugExport -EnvVars (Get-AndroidExportEnv)
  } else {
    Write-Host "Release-signing the APK using $($signing.Source)."
    Export-Preset $androidApkPreset $apkFile -EnvVars (Get-AndroidExportEnv $signing.Env)
  }
  Write-Host "Built Android APK (emulator / sideload): $apkFile"
}

function Export-AndroidBundle {
  if ($null -eq (Get-PresetIndex $androidBundlePreset)) {
    throw "Export preset '$androidBundlePreset' not found in export_presets.cfg."
  }
  Test-AndroidPresetsInSync
  $aabFile = Join-Path $releaseDir "android-bundle\briscola.aab"
  $fbEnv = Resolve-FirebaseEnv "prod"
  Initialize-AndroidBuildTemplate
  Apply-AndroidLocalesConfig
  Apply-FirebaseAndroidOverlay $fbEnv -RequireConfig
  if ($AndroidDebug) {
    Write-Warning "-AndroidDebug: building a debug-signed bundle. Play Console will not accept it; use it only to test with bundletool."
    Export-Preset $androidBundlePreset $aabFile -DebugExport -EnvVars (Get-AndroidExportEnv)
  } else {
    $signing = Get-AndroidReleaseSigning $androidBundlePreset
    if (-not $signing) {
      throw "No Android release keystore available. Play Console needs a release-signed bundle: add keystore.properties (storeFile, storePassword, keyAlias, keyPassword) to the project root, or set Keystore -> Release, Release User and Release Password on the '$androidBundlePreset' preset in Godot."
    }
    Write-Host "Release-signing the bundle using $($signing.Source)."
    Export-Preset $androidBundlePreset $aabFile -EnvVars (Get-AndroidExportEnv $signing.Env)
  }
  Write-Host "Built Android App Bundle (Play Console upload): $aabFile"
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
  Export-AndroidApk
}

if ($Target -eq "AndroidBundle") {
  Export-AndroidBundle
} elseif ($Target -eq "All") {
  # "All" should not fail on a machine without the upload key: build the bundle only when it can be signed.
  if ($AndroidDebug -or (Get-AndroidReleaseSigning $androidBundlePreset)) {
    Export-AndroidBundle
  } else {
    Write-Warning "Skipping the Play Store bundle: no Android release keystore available (see ./build.ps1 -Target AndroidBundle)."
  }
}
