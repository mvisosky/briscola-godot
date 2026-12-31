<#
.SYNOPSIS
  Compares two screenshot captures pixel by pixel and reports which screens changed.

.DESCRIPTION
  Pairs the PNGs under -Before and -After by relative path (e.g. phone\phone_menu.png).
  For each pair it reports how many pixels differ and the rectangle that contains them,
  and writes a picture of the difference to -DiffDir: the "after" image dimmed, with every
  changed pixel in magenta.

  Screens matching -Static contain no animation or random content, so any difference in
  them is caused by the code. The other screens (animated portraits, random deals) differ
  between any two runs and have to be judged by eye.

  Exit code 1 when a static screen differs, a screen changed size, or a screen exists on one
  side only. Exit code 0 otherwise.

.EXAMPLE
  ./compare-shots.ps1 -Before C:\Temp\briscola-shots\before -After C:\Temp\briscola-shots\after
#>
param(
  [Parameter(Mandatory)][string]$Before,
  [Parameter(Mandatory)][string]$After,
  # Default: a "diff" folder next to -After.
  [string]$DiffDir,
  # File names (regular expression) of the screens that are identical from run to run:
  # Card Decks, Options opened from the menu, and the Language Picker sub-modal.
  # Options opened during a game is not one of them.
  [string]$Static = '^(desktop|tablet|phone)_(decks|options|options_lang)\.png$',
  # Largest per-channel difference (0-255) that still counts as "same pixel".
  [ValidateRange(0, 255)][int]$Tolerance = 0
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

# Byte-array comparison in C#: a PowerShell loop over a million pixels takes several seconds per image.
if (-not ("ShotDiff" -as [type])) {
  Add-Type -TypeDefinition @"
public static class ShotDiff {
  // a, b, vis: BGRA bytes, 4 per pixel, rows of width*4. Returns { changed, minX, minY, maxX, maxY }.
  // vis receives b dimmed, with changed pixels in magenta.
  public static int[] Compare(byte[] a, byte[] b, byte[] vis, int width, int height, int tolerance) {
    int changed = 0, minX = width, minY = height, maxX = -1, maxY = -1;
    for (int y = 0; y < height; y++) {
      int row = y * width * 4;
      for (int x = 0; x < width; x++) {
        int i = row + x * 4;
        bool diff = false;
        for (int k = 0; k < 4; k++) {
          int d = a[i + k] - b[i + k];
          if (d < 0) d = -d;
          if (d > tolerance) { diff = true; break; }
        }
        if (diff) {
          changed++;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
          vis[i] = 255; vis[i + 1] = 0; vis[i + 2] = 255; vis[i + 3] = 255;
        } else {
          vis[i] = (byte)(b[i] / 3); vis[i + 1] = (byte)(b[i + 1] / 3); vis[i + 2] = (byte)(b[i + 2] / 3); vis[i + 3] = 255;
        }
      }
    }
    return new int[] { changed, minX, minY, maxX, maxY };
  }
}
"@
}

function Read-Pixels([string]$path) {
  $bmp = [System.Drawing.Bitmap]::new($path)
  try {
    $rect = [System.Drawing.Rectangle]::new(0, 0, $bmp.Width, $bmp.Height)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
      $bytes = [byte[]]::new($bmp.Width * $bmp.Height * 4)   # stride is exactly width*4 at 32 bits per pixel
      [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
    } finally { $bmp.UnlockBits($data) }
    return @{ W = $bmp.Width; H = $bmp.Height; Bytes = $bytes }
  } finally { $bmp.Dispose() }
}

function Save-Pixels([byte[]]$bytes, [int]$w, [int]$h, [string]$path) {
  $bmp = [System.Drawing.Bitmap]::new($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    $rect = [System.Drawing.Rectangle]::new(0, 0, $w, $h)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    [System.Runtime.InteropServices.Marshal]::Copy($bytes, 0, $data.Scan0, $bytes.Length)
    $bmp.UnlockBits($data)
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally { $bmp.Dispose() }
}

function Get-Shots([string]$folder) {
  $map = @{}
  $base = (Resolve-Path $folder).Path.TrimEnd('\')
  # Names starting with "_" are contact sheets (contact-sheet.ps1), not screenshots.
  foreach ($f in Get-ChildItem $base -Recurse -Filter *.png | Where-Object { $_.Name -notlike "_*" }) { $map[$f.FullName.Substring($base.Length + 1)] = $f.FullName }
  return $map
}

$beforeShots = Get-Shots $Before
$afterShots = Get-Shots $After
if ($beforeShots.Count -eq 0) { throw "No PNG files under -Before '$Before'." }
if ($afterShots.Count -eq 0) { throw "No PNG files under -After '$After'." }
if (-not $DiffDir) { $DiffDir = Join-Path (Split-Path (Resolve-Path $After).Path -Parent) "diff" }

$rows = @()
$bad = 0
foreach ($rel in (@($beforeShots.Keys) + @($afterShots.Keys) | Sort-Object -Unique)) {
  $leaf = Split-Path $rel -Leaf
  $isStatic = $leaf -match $Static
  $row = [ordered]@{ Screen = $rel; Kind = $(if ($isStatic) { "static" } else { "varies" }); Result = ""; Changed = ""; Percent = ""; Region = "" }

  if (-not $beforeShots.ContainsKey($rel)) { $row.Result = "ONLY IN AFTER"; $bad++ }
  elseif (-not $afterShots.ContainsKey($rel)) { $row.Result = "ONLY IN BEFORE"; $bad++ }
  else {
    $a = Read-Pixels $beforeShots[$rel]
    $b = Read-Pixels $afterShots[$rel]
    if ($a.W -ne $b.W -or $a.H -ne $b.H) {
      $row.Result = "SIZE CHANGED"; $row.Region = "$($a.W)x$($a.H) -> $($b.W)x$($b.H)"; $bad++
    } else {
      $vis = [byte[]]::new($b.Bytes.Length)
      $r = [ShotDiff]::Compare($a.Bytes, $b.Bytes, $vis, $a.W, $a.H, $Tolerance)
      if ($r[0] -eq 0) {
        $row.Result = "identical"
      } else {
        $row.Changed = $r[0]
        $row.Percent = "{0:N2}%" -f (100.0 * $r[0] / ($a.W * $a.H))
        $row.Region = "x {0}-{1}, y {2}-{3}" -f $r[1], $r[3], $r[2], $r[4]
        if ($isStatic) { $row.Result = "CHANGED"; $bad++ } else { $row.Result = "differs" }
        $diffPath = Join-Path $DiffDir $rel
        New-Item -ItemType Directory -Force (Split-Path $diffPath -Parent) | Out-Null
        Save-Pixels $vis $a.W $a.H $diffPath
      }
    }
  }
  $rows += [pscustomobject]$row
}

$rows | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
$identical = @($rows | Where-Object Result -eq "identical").Count
$differs = @($rows | Where-Object Result -eq "differs").Count
Write-Host ("{0} screens: {1} identical, {2} differ in animated or random content (check by eye), {3} need attention." -f $rows.Count, $identical, $differs, $bad)
if ($differs + $bad -gt 0) { Write-Host "Difference pictures: $DiffDir" }
if ($bad -gt 0) { exit 1 }
exit 0
