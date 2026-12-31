<#
.SYNOPSIS
  Captures the game's verification screenshots for each device class into <OutDir>\<config>\.

.DESCRIPTION
  Runs the game once per config with --verify-shots. Each run opens a window, walks through
  every screen by itself, saves one PNG per screen and exits.

  Configs:
    desktop      landscape layout, 1280x800
    tablet       landscape layout with touch-sized controls, 1280x800
    phone        portrait layout, 540x1170 (19.5:9, the common phone shape)
    phone-16x9   portrait layout, 540x960  (shortest canvas: content is most cramped)
    phone-21x9   portrait layout, 480x1120 (tallest canvas: content is most stretched)

  The window size, the deck, the language and the tooltip option are pinned, so two captures
  differ only because of the code (plus the random deals and animations in the gameplay screens).
  The player's saved options are not modified.

.EXAMPLE
  ./capture-shots.ps1 -OutDir C:\Temp\briscola-shots\before
  ./capture-shots.ps1 -OutDir C:\Temp\briscola-shots\after -AllPhoneShapes
  ./capture-shots.ps1 -OutDir C:\Temp\briscola-shots\after -Config phone -Tooltip On
  ./capture-shots.ps1 -OutDir C:\Temp\briscola-shots\ar -Lang ar
#>
param(
  [Parameter(Mandatory)][string]$OutDir,
  [ValidateSet("desktop", "tablet", "phone", "phone-16x9", "phone-21x9")]
  [string[]]$Config = @("desktop", "tablet", "phone"),
  # Adds phone-16x9 and phone-21x9 to -Config.
  [switch]$AllPhoneShapes,
  # Card rank tooltips. They reserve space in the portrait play screen, so they change its layout.
  # "Saved" uses whatever the player last chose in Options.
  [ValidateSet("Off", "On", "Saved")][string]$Tooltip = "Off",
  # Deck style id (see DeckStyles.get_all_styles()), or "saved" for the player's current deck.
  [string]$Deck = "classico",
  # UI locale code (see Locales.ALL in src/core/locales.gd), or "saved" for the player's current language.
  [string]$Lang = "en",
  # Another checkout of the project to capture from (e.g. a git worktree of the commit before
  # your change). Default: the project this script belongs to.
  [string]$ProjectPath,
  [string]$GodotPath = "F:\Godot_v4.7.2-stable_win64",
  # A run that has not exited by then is ended; a script error can leave the window open forever.
  [int]$TimeoutSec = 240
)

$ErrorActionPreference = "Stop"

if ($ProjectPath) {
  $root = (Resolve-Path $ProjectPath).Path.TrimEnd('\')
  if (-not (Test-Path (Join-Path $root "project.godot"))) { throw "No project.godot in -ProjectPath '$root'." }
  if (-not (Test-Path (Join-Path $root ".godot\imported"))) {
    throw "'$root' has not been imported yet, so the game would start without its card images. Run once: Godot --headless --path `"$root`" --import --quit"
  }
} else {
  # The nearest parent folder that holds project.godot.
  $root = $PSScriptRoot
  while ($root -and -not (Test-Path (Join-Path $root "project.godot"))) { $root = Split-Path $root -Parent }
  if (-not $root) { throw "project.godot not found in any parent of $PSScriptRoot" }
}

$godot = Get-ChildItem $GodotPath -Filter "Godot_v*_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $godot) { throw "No Godot console executable (Godot_v*_console.exe) in '$GodotPath'. Pass -GodotPath." }

$sizes = [ordered]@{
  "desktop"    = @{ Device = "desktop"; W = 1280; H = 800 }
  "tablet"     = @{ Device = "tablet";  W = 1280; H = 800 }
  "phone"      = @{ Device = "phone";   W = 540;  H = 1170 }
  "phone-16x9" = @{ Device = "phone";   W = 540;  H = 960 }
  "phone-21x9" = @{ Device = "phone";   W = 480;  H = 1120 }
}

if ($AllPhoneShapes) { $Config = @($Config) + "phone-16x9", "phone-21x9" }
$Config = @($sizes.Keys | Where-Object { $Config -contains $_ })   # de-duplicated, in a fixed order

# A window taller than the screen gets clamped by Windows, which would silently change the shape.
# Shrink the phone windows together when the screen is too short for them.
Add-Type -AssemblyName System.Windows.Forms
$workH = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height
$phoneScale = [math]::Min(1.0, ($workH - 60) / 1170.0)
if ($phoneScale -lt 1.0) {
  Write-Host ("Screen is {0} px tall: phone windows are captured at {1:P0} size." -f $workH, $phoneScale)
}

$OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)
if ($OutDir.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
  $rel = $OutDir.Substring($root.Length).TrimStart('\', '/')
  $top = Join-Path $root (($rel -split '[\\/]')[0])
  if (-not (Test-Path (Join-Path $top ".gdignore"))) {
    Write-Warning "OutDir is inside the project and '$top' has no .gdignore: Godot will import these PNGs and pack them into builds. Use a folder outside the project."
  }
}

Add-Type -AssemblyName System.Drawing
$failed = $false
$summary = @()

foreach ($name in $Config) {
  $c = $sizes[$name]
  $w = $c.W; $h = $c.H
  if ($c.Device -eq "phone" -and $phoneScale -lt 1.0) {
    $w = [int]([math]::Round($w * $phoneScale / 2) * 2)
    $h = [int]([math]::Round($h * $phoneScale / 2) * 2)
  }
  $dir = Join-Path $OutDir $name
  New-Item -ItemType Directory -Force $dir | Out-Null
  # Clear this config's previous shots, so a stale file can never pass for a new one.
  Get-ChildItem $dir -File | Where-Object { $_.Name -like "$($c.Device)_*.png" -or $_.Name -in "godot.log", "_sheet.png" } | Remove-Item -Force

  $psi = [System.Diagnostics.ProcessStartInfo]::new($godot.FullName)
  foreach ($a in @("--path", $root, "--", "--simulate-device=$($c.Device)", "--simulate-size=${w}x${h}", "--verify-shots=$dir")) { $psi.ArgumentList.Add($a) }
  if ($Tooltip -eq "On") { $psi.ArgumentList.Add("--verify-card-tooltip") }
  elseif ($Tooltip -eq "Off") { $psi.ArgumentList.Add("--verify-no-card-tooltip") }
  if ($Deck -and $Deck -ne "saved") { $psi.ArgumentList.Add("--verify-deck=$Deck") }
  if ($Lang -and $Lang -ne "saved") { $psi.ArgumentList.Add("--verify-lang=$Lang") }
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false

  Write-Host "Capturing $name (${w}x${h})..."
  $clock = [System.Diagnostics.Stopwatch]::StartNew()
  $proc = [System.Diagnostics.Process]::Start($psi)
  $stdout = $proc.StandardOutput.ReadToEndAsync()
  $stderr = $proc.StandardError.ReadToEndAsync()
  $timedOut = -not $proc.WaitForExit($TimeoutSec * 1000)
  if ($timedOut) { try { $proc.Kill($true) } catch { } }   # the process this script started, and its children
  [void][System.Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), 5000)
  $clock.Stop()

  $log = ""
  if ($stdout.IsCompleted) { $log += $stdout.Result }
  if ($stderr.IsCompleted) { $log += $stderr.Result }
  Set-Content -Path (Join-Path $dir "godot.log") -Value $log -Encoding utf8

  $shots = @(Get-ChildItem $dir -Filter "$($c.Device)_*.png")
  $scriptErrors = @($log -split "`r?`n" | Where-Object { $_ -match '^\s*SCRIPT ERROR:' })
  $shotSize = "-"
  if ($shots.Count -gt 0) {
    $img = [System.Drawing.Image]::FromFile($shots[0].FullName)
    $shotSize = "$($img.Width)x$($img.Height)"
    $img.Dispose()
  }

  $problem = ""
  if ($timedOut) { $problem = "did not exit within $TimeoutSec s (ended)" }
  elseif ($proc.ExitCode -ne 0) { $problem = "exit code $($proc.ExitCode)" }
  elseif ($shots.Count -eq 0) { $problem = "no screenshots saved" }
  elseif ($scriptErrors.Count -gt 0) { $problem = "$($scriptErrors.Count) script error(s)" }
  elseif ($shotSize -ne "${w}x${h}") { $problem = "window was $shotSize, not ${w}x${h}" }
  if ($problem) { $failed = $true }

  $summary += [pscustomobject]@{
    Config  = $name
    Shots   = $shots.Count
    Size    = $shotSize
    Seconds = [math]::Round($clock.Elapsed.TotalSeconds)
    Result  = $(if ($problem) { "FAILED: $problem" } else { "ok" })
  }
  if ($scriptErrors.Count -gt 0) {
    Write-Host "  Script errors (full log: $(Join-Path $dir 'godot.log')):"
    $scriptErrors | Select-Object -First 5 | ForEach-Object { Write-Host "    $($_.Trim())" }
  }
}

$summary | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "Saved under: $OutDir"
Write-Host "Options: deck=$Deck, lang=$Lang, tooltips=$Tooltip"
if ($failed) { exit 1 }
exit 0
