<#
.SYNOPSIS
  Starts an Android emulator, installs the Briscola APK on it, and launches the game.

.DESCRIPTION
  The emulator is chosen by its AVD name (run with -List to see them).
    -Action All      start the emulator if needed, install the APK, launch the game (default)
    -Action Start    start the emulator and wait until Android has finished booting
    -Action Install  install the APK on the running emulator (keeps the game's saved data)
    -Action Launch   (re)start the game on the running emulator
    -Action Stop     shut the emulator down and wait until it has fully exited

  The APK defaults to release\android\briscola.apk (build it with ./build.ps1 -Target Android)
  and the package name is read from the "Android" preset in export_presets.cfg.

.EXAMPLE
  ./emulator.ps1 -List
  ./emulator.ps1 medium_phone
  ./emulator.ps1 medium_tablet -Action Start
  ./emulator.ps1 medium_phone -Action Install
  ./emulator.ps1 medium_phone -Action Launch
  ./emulator.ps1 medium_phone -Action Install -Reinstall
  ./emulator.ps1 medium_phone -Action Stop
  ./emulator.ps1 medium_phone -Action Stop -Force
#>
param(
  [Parameter(Position = 0)]
  [string]$Avd,
  [ValidateSet("All", "Start", "Install", "Launch", "Stop")]
  [string]$Action = "All",
  [string]$Apk,
  [string]$Package,
  # Install only: if the installed copy was signed with a different key (or is a newer version),
  # remove it first. This deletes the game's saved options and stats on that emulator.
  [switch]$Reinstall,
  # Stop only: end the emulator's process if it does not shut down by itself (e.g. it is frozen).
  # Whatever the emulator had not saved yet is lost.
  [switch]$Force,
  [switch]$List,
  [int]$BootTimeoutSec = 300
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot

# --- Android SDK tools (neither needs to be on PATH) ---
$sdk = $null
foreach ($candidate in $env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA "Android\Sdk")) {
  if ($candidate -and (Test-Path (Join-Path $candidate "platform-tools\adb.exe"))) { $sdk = $candidate; break }
}
if (-not $sdk) { throw "Android SDK not found. Set ANDROID_HOME to the SDK folder (the one containing 'platform-tools' and 'emulator')." }
$adb = Join-Path $sdk "platform-tools\adb.exe"
$emulatorExe = Join-Path $sdk "emulator\emulator.exe"
if (-not (Test-Path $emulatorExe)) { throw "Android Emulator not found at '$emulatorExe'. Install it from Android Studio's SDK Manager (SDK Tools -> Android Emulator)." }

# Runs adb with a time limit and returns everything it printed, trimmed.
# Returns $null when adb does not answer in time: a frozen or half-started emulator makes adb wait
# forever, and nothing in this script should hang because of that.
function Invoke-AdbTimed([int]$timeoutSec, [string[]]$adbArgs) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $adb
  $psi.Arguments = ($adbArgs | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $proc = [System.Diagnostics.Process]::Start($psi)
  $stdout = $proc.StandardOutput.ReadToEndAsync()
  $stderr = $proc.StandardError.ReadToEndAsync()
  if (-not $proc.WaitForExit($timeoutSec * 1000)) {
    try { $proc.Kill() } catch { }
    return $null
  }
  [void][System.Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), 3000)
  $text = ""
  if ($stdout.IsCompleted) { $text += $stdout.Result }
  if ($stderr.IsCompleted) { $text += $stderr.Result }
  return $text.Trim()
}

# Quick adb queries (20 s limit).
function Invoke-Adb { return (Invoke-AdbTimed 20 $args) }

# Names of the virtual devices defined on this machine.
function Get-AvdNames {
  return @(& $emulatorExe -list-avds 2>$null | Where-Object { $_ -match '^[\w.\-]+$' })
}

# The emulator process currently running AVD $name (also while it is starting up or shutting down), or $null.
function Get-EmulatorProcess([string]$name) {
  $pattern = '-avd\s+"?' + [regex]::Escape($name) + '"?(\s|$)'
  return (Get-CimInstance Win32_Process -Filter "Name LIKE 'qemu-system%'" | Where-Object { $_.CommandLine -match $pattern } | Select-Object -First 1)
}

# Serial (e.g. emulator-5554) of the running emulator whose AVD is $name, or $null.
# Each emulator is asked for its AVD name, so it does not matter how or in what order they were started.
function Get-EmulatorSerial([string]$name) {
  $devices = Invoke-Adb devices
  if ($null -eq $devices) { return $null }
  foreach ($line in ($devices -split "`r?`n")) {
    if ($line -match '^(emulator-\d+)\s+(device|offline)') {
      $serial = $Matches[1]
      $reply = Invoke-AdbTimed 6 @("-s", $serial, "emu", "avd", "name")
      if ($reply -and ((($reply -split "`r?`n")[0]).Trim() -eq $name)) { return $serial }
    }
  }
  return $null
}

# Blocks until Android has finished booting and can install apps.
function Wait-EmulatorBoot([string]$serial) {
  $deadline = (Get-Date).AddSeconds($BootTimeoutSec)
  $announced = $false
  while ($true) {
    if ((Invoke-Adb -s $serial shell getprop sys.boot_completed) -eq "1" -and (Invoke-Adb -s $serial shell pm path android) -like "package:*") { break }
    if (-not $announced) { Write-Host "Waiting for Android to finish booting on $serial..."; $announced = $true }
    if ((Get-Date) -gt $deadline) {
      throw "'$Avd' ($serial) did not finish booting within $BootTimeoutSec seconds. If its window is frozen, end it with: ./emulator.ps1 $Avd -Action Stop -Force"
    }
    Start-Sleep -Seconds 2
  }
}

# Starts the emulator unless it is already running; returns its serial once Android is ready.
function Start-Emulator {
  $serial = Get-EmulatorSerial $Avd
  if (-not $serial -and (Get-EmulatorProcess $Avd)) {
    # A process exists but is not answering yet: it is either still starting or still shutting
    # down (saving its state). Starting a second copy now can freeze both, so wait it out.
    Write-Host "An emulator process for '$Avd' already exists; waiting for it to finish starting or shutting down..."
    $deadline = (Get-Date).AddSeconds(90)
    while (-not $serial -and (Get-EmulatorProcess $Avd)) {
      if ((Get-Date) -gt $deadline) {
        throw "The existing '$Avd' emulator process is not responding. End it with: ./emulator.ps1 $Avd -Action Stop -Force"
      }
      Start-Sleep -Seconds 2
      $serial = Get-EmulatorSerial $Avd
    }
  }
  if ($serial) {
    Write-Host "Emulator '$Avd' is already running ($serial)."
  } else {
    Write-Host "Starting emulator '$Avd'..."
    Start-Process -FilePath $emulatorExe -ArgumentList "-avd", $Avd | Out-Null
    $deadline = (Get-Date).AddSeconds($BootTimeoutSec)
    while (-not $serial) {
      if ((Get-Date) -gt $deadline) { throw "Emulator '$Avd' did not appear within $BootTimeoutSec seconds." }
      Start-Sleep -Seconds 2
      $serial = Get-EmulatorSerial $Avd
    }
  }
  Wait-EmulatorBoot $serial
  Write-Host "Emulator '$Avd' is ready ($serial)."
  return $serial
}

# Serial of the already-running emulator, ready for use; stops with a hint if it is not running.
function Get-RunningEmulator {
  $serial = Get-EmulatorSerial $Avd
  if (-not $serial) { throw "Emulator '$Avd' is not running. Start it with: ./emulator.ps1 $Avd -Action Start" }
  Wait-EmulatorBoot $serial
  return $serial
}

# Package name of the "Android" export preset (the APK this script installs).
function Get-PresetPackageName {
  $inPreset = $false
  $inOptions = $false
  foreach ($line in Get-Content (Join-Path $root "export_presets.cfg")) {
    if ($line -match '^\[preset\.\d+\]$') { $inPreset = $false; $inOptions = $false }
    elseif ($line -eq 'name="Android"') { $inPreset = $true }
    elseif ($inPreset -and $line -match '^\[preset\.\d+\.options\]$') { $inOptions = $true }
    elseif ($inOptions -and $line -match '^package/unique_name="(.+)"$') { return $Matches[1] }
  }
  throw "Could not read package/unique_name of the 'Android' preset from export_presets.cfg. Pass -Package <name>."
}

function Install-Game([string]$serial) {
  if (-not (Test-Path $Apk)) { throw "APK not found: $Apk`nBuild it first with: ./build.ps1 -Target Android" }
  $sizeMb = [math]::Round((Get-Item $Apk).Length / 1MB)
  Write-Host "Installing $(Split-Path -Leaf $Apk) ($sizeMb MB) on '$Avd' ($serial); this can take a minute..."
  $installArgs = @("-s", $serial, "install", "-r", (Resolve-Path $Apk).Path)
  $out = Invoke-AdbTimed 900 $installArgs
  if ($out -match 'INSTALL_FAILED_UPDATE_INCOMPATIBLE|INSTALL_FAILED_VERSION_DOWNGRADE') {
    if (-not $Reinstall) {
      throw "The copy already installed on '$Avd' was signed with a different key or is a newer version, so Android will not replace it.`nRe-run with -Reinstall to remove it first (this deletes the game's saved options and stats on that emulator)."
    }
    Write-Host "Removing the installed copy of $Package first (-Reinstall)..."
    [void](Invoke-AdbTimed 120 @("-s", $serial, "uninstall", $Package))
    $out = Invoke-AdbTimed 900 $installArgs
  }
  if ($null -eq $out) { throw "Install on '$Avd' did not finish within 15 minutes; the emulator may be frozen." }
  if ($out -notmatch '(?m)^Success') { throw "Install failed on '$Avd':`n$out" }
  Write-Host "Installed $Package on '$Avd'."
}

function Start-Game([string]$serial) {
  # Stop any running copy first so the game always starts fresh (e.g. right after an install).
  [void](Invoke-Adb -s $serial shell am force-stop $Package)
  $out = Invoke-Adb -s $serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1
  if ($null -eq $out) { throw "'$Avd' did not respond when launching the game." }
  if ($out -match 'No activities found|monkey aborted') {
    throw "$Package is not installed on '$Avd'. Install it with: ./emulator.ps1 $Avd -Action Install"
  }
  Write-Host "Launched $Package on '$Avd'."
}

# Asks the emulator to shut down and waits until its process has really exited. It saves its state
# on the way out, and an emulator restarted before that finishes can freeze.
function Stop-Emulator {
  $serial = Get-EmulatorSerial $Avd
  $proc = Get-EmulatorProcess $Avd
  if (-not $serial -and -not $proc) { Write-Host "Emulator '$Avd' is not running."; return }
  if ($serial) {
    Write-Host "Shutting down emulator '$Avd' ($serial)..."
    [void](Invoke-Adb -s $serial emu kill)
  }
  $deadline = (Get-Date).AddSeconds($(if ($serial) { 90 } else { 5 }))
  while ((Get-EmulatorProcess $Avd) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 1 }
  $proc = Get-EmulatorProcess $Avd
  if ($proc) {
    if (-not $Force) {
      throw "Emulator '$Avd' did not shut down (it may be frozen). End its process with: ./emulator.ps1 $Avd -Action Stop -Force`n(Anything the emulator had not saved yet is lost.)"
    }
    Write-Host "Emulator '$Avd' is not responding; ending its process (-Force)..."
    Stop-Process -Id $proc.ProcessId -Force
    while (Get-EmulatorProcess $Avd) { Start-Sleep -Seconds 1 }
  }
  Write-Host "Stopped emulator '$Avd'."
}

# --- Main ---
$avds = Get-AvdNames
if ($List -or -not $Avd) {
  Write-Host "Android virtual devices on this machine:"
  foreach ($name in $avds) {
    $serial = Get-EmulatorSerial $name
    $state = if ($serial) { "running ($serial)" } elseif (Get-EmulatorProcess $name) { "starting, shutting down, or not responding" } else { "not running" }
    Write-Host ("  {0,-28} {1}" -f $name, $state)
  }
  if ($avds.Count -eq 0) { Write-Host "  (none - create one in Android Studio's Device Manager)" }
  if (-not $List) {
    Write-Host ""
    Write-Host "Usage: ./emulator.ps1 <avd name> [-Action All|Start|Install|Launch|Stop]"
    exit 1
  }
  exit 0
}
if ($avds -notcontains $Avd) {
  throw "No emulator named '$Avd'. Available: $($avds -join ', ')"
}

if (-not $Apk) { $Apk = Join-Path $root "release\android\briscola.apk" }
if (-not $Package -and $Action -in "All", "Install", "Launch") { $Package = Get-PresetPackageName }

switch ($Action) {
  "Start"   { [void](Start-Emulator) }
  "Install" { Install-Game (Get-RunningEmulator) }
  "Launch"  { Start-Game (Get-RunningEmulator) }
  "Stop"    { Stop-Emulator }
  "All" {
    $serial = Start-Emulator
    Install-Game $serial
    Start-Game $serial
  }
}
