<#
.SYNOPSIS
  Builds one labelled thumbnail sheet from every PNG in a folder, for a quick first look.

.DESCRIPTION
  The sheet is saved as _sheet.png inside the folder (compare-shots.ps1 skips files whose
  name starts with "_"). Thumbnails are for spotting what to open; judge text size, clipping
  and overlap on the full-size screenshot.

.EXAMPLE
  ./contact-sheet.ps1 -Folder C:\Temp\briscola-shots\after\phone
#>
param(
  [Parameter(Mandatory)][string]$Folder,
  [string]$OutFile,
  # 0 = chosen from the image shape: tall images 300 wide, wide images 600 wide.
  [int]$ThumbWidth = 0,
  # 0 = as many as fit in about 1800 pixels.
  [int]$PerRow = 0
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$Folder = (Resolve-Path $Folder).Path
if (-not $OutFile) { $OutFile = Join-Path $Folder "_sheet.png" }
$files = @(Get-ChildItem $Folder -Filter *.png | Where-Object { $_.Name -notlike "_*" } | Sort-Object Name)
if ($files.Count -eq 0) { throw "No PNG files in '$Folder'." }

$first = [System.Drawing.Image]::FromFile($files[0].FullName)
$aspect = $first.Height / $first.Width
$first.Dispose()
if ($ThumbWidth -le 0) { $ThumbWidth = if ($aspect -gt 1) { 300 } else { 600 } }
if ($PerRow -le 0) { $PerRow = [math]::Max(1, [math]::Floor(1800 / $ThumbWidth)) }
$PerRow = [math]::Min($PerRow, $files.Count)

$thumbH = [int]($ThumbWidth * $aspect)
$labelH = 22
$rows = [math]::Ceiling($files.Count / $PerRow)
$sheet = [System.Drawing.Bitmap]::new([int]($ThumbWidth * $PerRow), [int](($thumbH + $labelH) * $rows))
$g = [System.Drawing.Graphics]::FromImage($sheet)
$g.Clear([System.Drawing.Color]::FromArgb(30, 30, 30))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$font = [System.Drawing.Font]::new("Segoe UI", 11)
for ($i = 0; $i -lt $files.Count; $i++) {
  $img = [System.Drawing.Image]::FromFile($files[$i].FullName)
  $x = ($i % $PerRow) * $ThumbWidth
  $y = [math]::Floor($i / $PerRow) * ($thumbH + $labelH)
  $g.DrawImage($img, [int]$x, [int]($y + $labelH), [int]$ThumbWidth, [int]$thumbH)
  $g.DrawString($files[$i].BaseName, $font, [System.Drawing.Brushes]::White, [single]($x + 3), [single]($y + 1))
  $img.Dispose()
}
$font.Dispose()
$g.Dispose()
$sheet.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$sheet.Dispose()
Write-Host "Contact sheet ($($files.Count) screenshots): $OutFile"
