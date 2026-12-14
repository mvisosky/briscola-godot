<#
.SYNOPSIS
  Helpers for driving the game on a running Android emulator: taps, swipes, screenshots, state.

.DESCRIPTION
  Dot-source this file, then call its functions. Every shell call starts from nothing, so
  dot-source it at the start of each command:

    . .agents/skills/android-device-check/scripts/device.ps1 -Avd medium_phone -OutDir C:\Temp\briscola-device\phone
    Save-Screenshot menu -Grid
    Send-Tap 540 1500

  Functions:
    Get-DeviceState                    screen size, rotation, what is in front, orientation the game asked for
    Wait-Game [-TimeoutSec 40]         wait until the game is in front and has had time to draw
    Save-Screenshot <name> [-Grid]     <OutDir>\<name>.png; -Grid adds <name>.grid.png with pixel coordinates
    Send-Tap <x> <y>                   tap, in screen pixels (the same pixels as a screenshot)
    Send-Hold <x> <y> [<ms>]           press and hold (on the empty table this speeds the game up)
    Send-Swipe <x1> <y1> <x2> <y2> [<ms>]
    Send-PlayfieldTap <x> <y>          tap a point given in the game's playfield coordinates
    Get-GameLog [-Lines 60] [-ErrorsOnly]
    Get-DeviceLoad                     load average and free memory; a thrashing emulator answers 10 s late
    Set-DeviceDisplaySize 1080x1920    act as a screen of another size (9:16 store screenshots)
    Reset-DeviceDisplaySize            undo that; always run it when finished
    ConvertTo-StorePng <src> <dest>    copy a screenshot as 24-bit PNG without alpha, for Play Console

  Every adb call has a time limit: adb waits forever on a frozen emulator.
#>
param(
  [Parameter(Mandatory)][string]$Avd,
  # Where Save-Screenshot writes. Keep it outside the project: Godot imports any PNG it finds there.
  [string]$OutDir,
  # Default: the package name of the "Android" export preset.
  [string]$Package
)

$ErrorActionPreference = "Stop"

$script:DeviceRoot = $PSScriptRoot
while ($script:DeviceRoot -and -not (Test-Path (Join-Path $script:DeviceRoot "project.godot"))) { $script:DeviceRoot = Split-Path $script:DeviceRoot -Parent }
if (-not $script:DeviceRoot) { throw "project.godot not found in any parent of $PSScriptRoot" }

$script:DeviceAdb = $null
foreach ($candidate in $env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA "Android\Sdk")) {
  if ($candidate -and (Test-Path (Join-Path $candidate "platform-tools\adb.exe"))) { $script:DeviceAdb = Join-Path $candidate "platform-tools\adb.exe"; break }
}
if (-not $script:DeviceAdb) { throw "Android SDK not found. Set ANDROID_HOME to the SDK folder." }

# Runs adb with a time limit and returns what it printed (trimmed); $null if it did not answer in time.
function Invoke-DeviceAdbRaw([int]$timeoutSec, [string[]]$adbArgs) {
  $psi = [System.Diagnostics.ProcessStartInfo]::new($script:DeviceAdb)
  foreach ($a in $adbArgs) { $psi.ArgumentList.Add($a) }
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

# adb against this emulator; stops with a clear message when the emulator does not answer.
function Invoke-DeviceAdb {
  $out = Invoke-DeviceAdbRaw 30 (@("-s", $script:DeviceSerial) + $args)
  if ($null -eq $out) {
    throw "Emulator '$Avd' ($script:DeviceSerial) did not answer within 30 s; it may be frozen. End it with: ./emulator.ps1 $Avd -Action Stop -Force"
  }
  return $out
}

# Serial of the running emulator whose AVD is $Avd. Each emulator is asked for its AVD name,
# so the order in which they were started does not matter.
$script:DeviceSerial = $null
$devices = Invoke-DeviceAdbRaw 20 @("devices")
foreach ($line in ("$devices" -split "`r?`n")) {
  if ($line -match '^(emulator-\d+)\s+device') {
    $reply = Invoke-DeviceAdbRaw 6 @("-s", $Matches[1], "emu", "avd", "name")
    if ($reply -and ((($reply -split "`r?`n")[0]).Trim() -eq $Avd)) { $script:DeviceSerial = $Matches[1]; break }
  }
}
if (-not $script:DeviceSerial) { throw "Emulator '$Avd' is not running. Start it with: ./emulator.ps1 $Avd -Action Start" }

if (-not $Package) {
  $inPreset = $false; $inOptions = $false
  foreach ($line in Get-Content (Join-Path $script:DeviceRoot "export_presets.cfg")) {
    if ($line -match '^\[preset\.\d+\]$') { $inPreset = $false; $inOptions = $false }
    elseif ($line -eq 'name="Android"') { $inPreset = $true }
    elseif ($inPreset -and $line -match '^\[preset\.\d+\.options\]$') { $inOptions = $true }
    elseif ($inOptions -and $line -match '^package/unique_name="(.+)"$') { $Package = $Matches[1]; break }
  }
  if (-not $Package) { throw "Could not read the package name of the 'Android' preset from export_presets.cfg. Pass -Package." }
}
$script:DevicePackage = $Package

if ($OutDir) {
  $OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)
  New-Item -ItemType Directory -Force $OutDir | Out-Null
}
$script:DeviceOutDir = $OutDir

# Current screen size in pixels, as the game sees it (already rotated).
function Get-DeviceScreenSize {
  $displays = Invoke-DeviceAdb shell dumpsys window displays
  if ($displays -match 'cur=(\d+)x(\d+)') { return @{ W = [int]$Matches[1]; H = [int]$Matches[2] } }
  $size = Invoke-DeviceAdb shell wm size
  if ($size -match '(\d+)x(\d+)') { return @{ W = [int]$Matches[1]; H = [int]$Matches[2] } }
  throw "Could not read the screen size of '$Avd'."
}

# The orientation the game's activity has asked Android for, e.g. SCREEN_ORIENTATION_PORTRAIT;
# $null when the game is not running. While the engine is still loading this is the value from
# the manifest (SCREEN_ORIENTATION_FULL_USER); LayoutMetrics replaces it once the game's scripts run.
function Get-GameRequestedOrientation {
  $activities = Invoke-DeviceAdb shell dumpsys activity activities
  $inGame = $false
  foreach ($line in ($activities -split "`r?`n")) {
    if ($line -match 'ActivityRecord\{') { $inGame = $line -match [regex]::Escape($script:DevicePackage + "/") }
    if ($inGame -and $line -match '^\s*requestedOrientation=(\S+)') { return $Matches[1] }
  }
  return $null
}

function Get-DeviceState {
  $screen = Get-DeviceScreenSize
  $window = Invoke-DeviceAdb shell dumpsys window
  $focus = if ($window -match 'mCurrentFocus=Window\{\S+ \S+ ([^\s}]+)\}') { $Matches[1] } else { "(unknown)" }
  $requested = Get-GameRequestedOrientation
  [pscustomobject]@{
    Avd                  = $Avd
    Serial               = $script:DeviceSerial
    Screen               = "$($screen.W)x$($screen.H)"
    Shape                = $(if ($screen.H -gt $screen.W) { "portrait" } else { "landscape" })
    InFront              = $focus
    GameInFront          = ($focus -like "$($script:DevicePackage)/*")
    RequestedOrientation = $(if ($requested) { $requested } else { "(game not running)" })
    GameSays             = $(if ($requested) { Get-GameReadyLine } else { $null })
  }
}

# The "Briscola ready: <layout> layout, canvas WxH, bounds ..." line the game prints once its menu
# exists (main.gd), from the current run; $null if it has not been printed yet.
function Get-GameReadyLine {
  $gamePid = (Invoke-DeviceAdb shell pidof $script:DevicePackage) -replace '\s.*$', ''
  if ($gamePid -notmatch '^\d+$') { return $null }
  $log = Invoke-DeviceAdbRaw 30 @("-s", $script:DeviceSerial, "logcat", "-d", "--pid=$gamePid", "-s", "godot:I")
  if ("$log" -match '(Briscola ready: [^\r\n]+)') { return $Matches[1].Trim() }
  return $null
}

# Waits until the game is in front and has printed its ready line, then a moment for the first
# frames. A cold start sits on the engine's splash screen for 10-20 s on an emulator, and taps sent
# before the menu exists are simply lost. Returns the ready line.
function Wait-Game([int]$TimeoutSec = 90, [double]$SettleSec = 2) {
  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  while ($true) {
    $window = Invoke-DeviceAdb shell dumpsys window
    if ($window -match ('mCurrentFocus=Window\{[^}]*' + [regex]::Escape($script:DevicePackage) + '/')) { break }
    if ((Get-Date) -gt $deadline) { throw "$script:DevicePackage did not come to the front on '$Avd' within $TimeoutSec s. Launch it with: ./emulator.ps1 $Avd -Action Launch" }
    Start-Sleep -Milliseconds 500
  }
  $ready = $null
  while (-not $ready -and (Get-Date) -lt $deadline) {
    $ready = Get-GameReadyLine
    if (-not $ready) { Start-Sleep -Milliseconds 700 }
  }
  if (-not $ready) {
    Write-Warning "No 'Briscola ready' line in the game's log after $TimeoutSec s. Either the game is stuck (see Get-GameLog), or this APK was built before that line was added. Take a screenshot to see what is on screen."
    return
  }
  Start-Sleep -Milliseconds ([int]($SettleSec * 1000))
  return $ready
}

# Makes the emulator behave as a screen of another size, e.g. 1080x1920 for 9:16 store screenshots.
# Screenshots and touch coordinates both follow the new size. The game must be relaunched
# afterwards. Always undo it with Reset-DeviceDisplaySize when done: the override survives a
# restart of the emulator.
function Set-DeviceDisplaySize([Parameter(Mandatory)][ValidatePattern('^\d+x\d+$')][string]$Size) {
  [void](Invoke-DeviceAdb shell wm size $Size)
  Start-Sleep -Seconds 2
  Write-Host "Display size of '$Avd' is now $Size. Relaunch the game, and run Reset-DeviceDisplaySize when finished."
}

function Reset-DeviceDisplaySize {
  [void](Invoke-DeviceAdb shell wm size reset)
  Start-Sleep -Seconds 2
  Write-Host "Display size of '$Avd' is back to: $((Invoke-DeviceAdb shell wm size) -replace '\s+', ' ')"
}

# How busy the emulator is. A 1-minute load average well above the number of cores (4 on these
# AVDs), or almost no free memory, means it is thrashing: taps then take 10 s to show and every
# screenshot is stale. Reboot it (Invoke-DeviceAdb reboot, then ./emulator.ps1 <avd> -Action Start).
function Get-DeviceLoad {
  $load = (Invoke-DeviceAdb shell cat /proc/loadavg) -split '\s+'
  $mem = Invoke-DeviceAdb shell cat /proc/meminfo
  $avail = if ($mem -match 'MemAvailable:\s+(\d+)') { [math]::Round([double]$Matches[1] / 1024) } else { -1 }
  [pscustomobject]@{ Load1Min = [double]$load[0]; Load5Min = [double]$load[1]; MemAvailableMB = $avail }
}

function Send-Tap([int]$X, [int]$Y) { [void](Invoke-DeviceAdb shell input tap $X $Y) }

function Send-Hold([int]$X, [int]$Y, [int]$Ms = 1500) { [void](Invoke-DeviceAdb shell input swipe $X $Y $X $Y $Ms) }

function Send-Swipe([int]$X1, [int]$Y1, [int]$X2, [int]$Y2, [int]$Ms = 400) { [void](Invoke-DeviceAdb shell input swipe $X1 $Y1 $X2 $Y2 $Ms) }

# Screen pixel for a point in the game's playfield coordinates, where (640, 400) is the screen centre.
# The canvas is 1280x800 in landscape and 720x1280 in portrait, scaled to fit and extended to fill the screen.
function ConvertTo-ScreenPixel([double]$X, [double]$Y) {
  $screen = Get-DeviceScreenSize
  $scale = if ($screen.H -gt $screen.W) { [math]::Min($screen.W / 720.0, $screen.H / 1280.0) } else { [math]::Min($screen.W / 1280.0, $screen.H / 800.0) }
  return @{ X = [int][math]::Round($screen.W / 2.0 + ($X - 640.0) * $scale); Y = [int][math]::Round($screen.H / 2.0 + ($Y - 400.0) * $scale) }
}

function Send-PlayfieldTap([double]$X, [double]$Y) {
  $p = ConvertTo-ScreenPixel $X $Y
  Send-Tap $p.X $p.Y
}

# Saves <OutDir>\<name>.png and returns its path. With -Grid also saves <name>.grid.png: the same
# picture with labelled lines every 100 pixels, for reading off where to tap.
function Save-Screenshot([Parameter(Mandatory)][string]$Name, [switch]$Grid) {
  if (-not $script:DeviceOutDir) { throw "Dot-source device.ps1 with -OutDir <folder> to save screenshots." }
  $file = Join-Path $script:DeviceOutDir "$Name.png"
  if (Test-Path $file) { Remove-Item $file -Force }
  [void](Invoke-DeviceAdb shell screencap -p /sdcard/__shot.png)
  [void](Invoke-DeviceAdbRaw 60 @("-s", $script:DeviceSerial, "pull", "/sdcard/__shot.png", $file))
  [void](Invoke-DeviceAdb shell rm -f /sdcard/__shot.png)
  if (-not (Test-Path $file)) { throw "Screenshot '$Name' was not saved." }
  if ($Grid) {
    Add-Type -AssemblyName System.Drawing
    $src = [System.Drawing.Image]::FromFile($file)
    $bmp = [System.Drawing.Bitmap]::new($src)
    $src.Dispose()
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $thin = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(110, 255, 255, 0), 1)
    $thick = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(200, 255, 255, 0), 3)
    $font = [System.Drawing.Font]::new("Consolas", [single]([math]::Min(30, [math]::Max(20, $bmp.Width / 45))), [System.Drawing.FontStyle]::Bold)
    $back = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(190, 0, 0, 0))
    for ($x = 100; $x -lt $bmp.Width; $x += 100) {
      $major = ($x % 500 -eq 0)
      $g.DrawLine($(if ($major) { $thick } else { $thin }), $x, 0, $x, $bmp.Height)
      if ($x % 200 -eq 0) {
        $label = "$x"; $sz = $g.MeasureString($label, $font)
        $g.FillRectangle($back, [single]($x + 3), [single]3, $sz.Width, $sz.Height)
        $g.DrawString($label, $font, [System.Drawing.Brushes]::Yellow, [single]($x + 3), [single]3)
      }
    }
    for ($y = 100; $y -lt $bmp.Height; $y += 100) {
      $major = ($y % 500 -eq 0)
      $g.DrawLine($(if ($major) { $thick } else { $thin }), 0, $y, $bmp.Width, $y)
      if ($y % 200 -eq 0) {
        $label = "$y"; $sz = $g.MeasureString($label, $font)
        $g.FillRectangle($back, [single]3, [single]($y + 3), $sz.Width, $sz.Height)
        $g.DrawString($label, $font, [System.Drawing.Brushes]::Yellow, [single]3, [single]($y + 3))
      }
    }
    $gridFile = Join-Path $script:DeviceOutDir "$Name.grid.png"
    $g.Dispose(); $thin.Dispose(); $thick.Dispose(); $font.Dispose(); $back.Dispose()
    $bmp.Save($gridFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    return $gridFile
  }
  return $file
}

# Saves a copy of a screenshot as a 24-bit PNG with no alpha channel. Android screenshots carry an
# alpha channel; Play Console's listing asks for JPEG or 24-bit PNG without one.
function ConvertTo-StorePng([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Destination) {
  Add-Type -AssemblyName System.Drawing
  $src = [System.Drawing.Image]::FromFile((Resolve-Path $Source).Path)
  try {
    $bmp = [System.Drawing.Bitmap]::new($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.DrawImageUnscaled($src, 0, 0)
    $g.Dispose()
  } finally { $src.Dispose() }
  $Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
  New-Item -ItemType Directory -Force (Split-Path $Destination -Parent) | Out-Null
  $bmp.Save($Destination, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# The game's log lines (Godot prints, script errors, engine errors, crashes), newest last.
# While the game is running this is the current run only; otherwise whatever earlier runs left.
# -ErrorsOnly keeps errors and the "at:" line that follows each. The warning "Failed to load
# cached shader, recompiling" appears on every launch and is not an error.
function Get-GameLog([int]$Lines = 60, [switch]$ErrorsOnly) {
  $gamePid = (Invoke-DeviceAdb shell pidof $script:DevicePackage) -replace '\s.*$', ''
  $logArgs = @("-s", $script:DeviceSerial, "logcat", "-d", "-v", "time")
  if ($gamePid -match '^\d+$') { $logArgs += "--pid=$gamePid" } else { $logArgs += @("-s", "godot:V", "AndroidRuntime:E") }
  $log = Invoke-DeviceAdbRaw 30 $logArgs
  if ($null -eq $log) { throw "Emulator '$Avd' did not return its log within 30 s." }
  $all = @($log -split "`r?`n" | Where-Object { $_ -and $_ -notmatch '^-+ beginning of' })
  if ($gamePid -match '^\d+$') { $all = @($all | Where-Object { $_ -match '[EIWDF]/(godot|AndroidRuntime)\s*\(' }) }
  if ($ErrorsOnly) {
    $kept = @()
    $keepNext = $false
    foreach ($line in $all) {
      if ($line -match '(SCRIPT |USER )?ERROR:|FATAL EXCEPTION|Exception') { $kept += $line; $keepNext = $true }
      elseif ($keepNext -and $line -match '\):\s+at: ') { $kept += $line; $keepNext = $false }
      else { $keepNext = $false }
    }
    $all = $kept
  }
  $all | Select-Object -Last $Lines
}

Write-Host "Device helper ready: $Avd ($script:DeviceSerial), package $script:DevicePackage$(if ($script:DeviceOutDir) { ", screenshots -> $script:DeviceOutDir" })"
