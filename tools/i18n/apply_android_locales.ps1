<#
.SYNOPSIS
  Idempotently generates Android 13+ locales_config.xml and wires android:localeConfig into AndroidManifest.xml.

.DESCRIPTION
  Reads the supported BCP-47 locale tags from src/core/locales.gd (single source of truth),
  writes android/build/src/main/res/xml/locales_config.xml, and ensures the <application> tag
  in android/build/src/main/AndroidManifest.xml declares android:localeConfig="@xml/locales_config".
  Called by build.ps1 for every Android APK/AAB export regardless of Firebase config.
#>
param(
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
)

$ErrorActionPreference = "Stop"

$androidBuild = Join-Path $ProjectRoot "android\build"
$manifestFile = Join-Path $androidBuild "src\main\AndroidManifest.xml"
$localesGd = Join-Path $ProjectRoot "src\core\locales.gd"
$xmlDir = Join-Path $androidBuild "src\main\res\xml"
$xmlOut = Join-Path $xmlDir "locales_config.xml"

if (-not (Test-Path $manifestFile)) {
  throw "AndroidManifest.xml not found at '$manifestFile'. Install the Android build template first."
}
if (-not (Test-Path $localesGd)) {
  throw "Locale registry not found at '$localesGd'."
}

function Write-Utf8NoBom([string]$path, [string]$text) {
  [System.IO.File]::WriteAllText($path, $text, [System.Text.UTF8Encoding]::new($false))
}

$gdText = Get-Content -Raw -Encoding UTF8 $localesGd
$matches = [regex]::Matches($gdText, '"bcp47"\s*:\s*"([^"]+)"')
if ($matches.Count -eq 0) {
  throw "No bcp47 entries found in '$localesGd'."
}

$tags = @()
foreach ($m in $matches) {
  $tag = $m.Groups[1].Value
  if ($tags -notcontains $tag) { $tags += $tag }
}

$lines = @(
  '<?xml version="1.0" encoding="utf-8"?>',
  '<locale-config xmlns:android="http://schemas.android.com/apk/res/android">'
)
foreach ($t in $tags) {
  $lines += "    <locale android:name=`"$t`" />"
}
$lines += '</locale-config>'

New-Item -ItemType Directory -Force $xmlDir | Out-Null
Write-Utf8NoBom $xmlOut (($lines -join "`n") + "`n")

$manifestText = Get-Content -Raw -Encoding UTF8 $manifestFile
if ($manifestText -notmatch 'android:localeConfig=') {
  $appPattern = '(<application\b[^>]*?android:label="@string/godot_project_name_string")'
  if ($manifestText -notmatch $appPattern) {
    throw "Could not locate <application android:label=...> in '$manifestFile'."
  }
  $manifestText = [regex]::Replace($manifestText, $appPattern, "`$1`n        android:localeConfig=`"@xml/locales_config`"", 1)
  Write-Utf8NoBom $manifestFile $manifestText
}

Write-Host "Android locales_config.xml applied ($($tags.Count) locales)."
