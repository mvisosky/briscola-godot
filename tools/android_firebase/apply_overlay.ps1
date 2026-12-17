<#
.SYNOPSIS
  Idempotently applies (or removes) the Firebase Crashlytics + Analytics overlay on android/build/.

.DESCRIPTION
  Because android/ is git-ignored and generated from Godot's export templates, this script patches
  android/build/ cleanly using delimited BEGIN/END BRISCOLA-FIREBASE markers when a matching
  google-services.<env>.json is present at the project root. If the config is missing (or -Remove
  is passed), any previously injected Firebase markers/files are cleanly stripped.
#>
param(
  [string]$ProjectRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
  [ValidateSet("test", "prod")]
  [string]$FirebaseEnv = "test",
  [switch]$RequireConfig,
  [switch]$Remove
)

$ErrorActionPreference = "Stop"

# Latest versions verified from Google Maven (dl.google.com) per firebase-crashlytics / firebase-analytics skills.
$GOOGLE_SERVICES_VERSION = "4.6.0"
$CRASHLYTICS_GRADLE_VERSION = "3.0.8"
$FIREBASE_BOM_VERSION = "35.3.0"

$androidBuild = Join-Path $ProjectRoot "android\build"
$settingsGradle = Join-Path $androidBuild "settings.gradle"
$buildGradle = Join-Path $androidBuild "build.gradle"
$manifestFile = Join-Path $androidBuild "src\main\AndroidManifest.xml"
$pluginDestDir = Join-Path $androidBuild "src\main\java\com\godot\game"
$pluginDest = Join-Path $pluginDestDir "BriscolaCrashlyticsPlugin.java"
$pluginSrc = Join-Path $PSScriptRoot "BriscolaCrashlyticsPlugin.java"
$buildGoogleServices = Join-Path $androidBuild "google-services.json"

if (-not (Test-Path $buildGradle)) {
  throw "Android build template not found at '$androidBuild'. Install the Android build template first."
}

function Write-Utf8NoBom([string]$path, [string]$text) {
  [System.IO.File]::WriteAllText($path, $text, [System.Text.UTF8Encoding]::new($false))
}

function Remove-MarkedBlock([string]$text, [string]$beginMarker, [string]$endMarker) {
  $escapedBegin = [regex]::Escape($beginMarker)
  $escapedEnd = [regex]::Escape($endMarker)
  $pattern = "(?ms)^[ \t]*$escapedBegin\r?\n.*?^[ \t]*$escapedEnd\r?\n?"
  return [regex]::Replace($text, $pattern, "")
}

function Strip-Overlay {
  if (Test-Path $settingsGradle) {
    $c = Get-Content -Raw $settingsGradle
    $c = Remove-MarkedBlock $c "// BEGIN BRISCOLA-FIREBASE" "// END BRISCOLA-FIREBASE"
    Write-Utf8NoBom $settingsGradle $c
  }
  if (Test-Path $buildGradle) {
    $c = Get-Content -Raw $buildGradle
    $c = Remove-MarkedBlock $c "// BEGIN BRISCOLA-FIREBASE-PLUGINS" "// END BRISCOLA-FIREBASE-PLUGINS"
    $c = Remove-MarkedBlock $c "// BEGIN BRISCOLA-FIREBASE-DEPS" "// END BRISCOLA-FIREBASE-DEPS"
    $c = Remove-MarkedBlock $c "// BEGIN BRISCOLA-FIREBASE-NDK" "// END BRISCOLA-FIREBASE-NDK"
    $c = Remove-MarkedBlock $c "// BEGIN BRISCOLA-FIREBASE-VERSION" "// END BRISCOLA-FIREBASE-VERSION"
    Write-Utf8NoBom $buildGradle $c
  }
  if (Test-Path $manifestFile) {
    $c = Get-Content -Raw $manifestFile
    $c = Remove-MarkedBlock $c "<!-- BEGIN BRISCOLA-FIREBASE -->" "<!-- END BRISCOLA-FIREBASE -->"
    $c = Remove-MarkedBlock $c "<!-- BEGIN BRISCOLA-FIREBASE-PERMS -->" "<!-- END BRISCOLA-FIREBASE-PERMS -->"
    Write-Utf8NoBom $manifestFile $c
  }
  if (Test-Path $pluginDest) { Remove-Item -Force $pluginDest }
  if (Test-Path $buildGoogleServices) { Remove-Item -Force $buildGoogleServices }
}

if ($Remove) {
  Strip-Overlay
  Write-Host "Firebase overlay removed from android/build/."
  exit 0
}

$envGoogleServices = Join-Path $ProjectRoot "google-services.$FirebaseEnv.json"
$legacyGoogleServices = Join-Path $ProjectRoot "google-services.json"
$resolvedConfig = $null
if (Test-Path $envGoogleServices) {
  $resolvedConfig = $envGoogleServices
} elseif ($FirebaseEnv -eq "test" -and (Test-Path $legacyGoogleServices)) {
  # Legacy fallback applies only to test so prod builds can never silently use an unlabelled config.
  $resolvedConfig = $legacyGoogleServices
}

if (-not $resolvedConfig) {
  Strip-Overlay
  if ($RequireConfig) {
    throw "Firebase config 'google-services.$FirebaseEnv.json' not found in '$ProjectRoot'. Add it before building for '$FirebaseEnv'."
  }
  Write-Warning "google-services.$FirebaseEnv.json not found in '$ProjectRoot'. Skipping Firebase Crashlytics + Analytics overlay for this build."
  exit 0
}

# Validate project_id and package name without printing any keys or secrets.
$cfgJson = Get-Content -Raw $resolvedConfig | ConvertFrom-Json
$projectId = if ($cfgJson.project_info -and $cfgJson.project_info.project_id) { [string]$cfgJson.project_info.project_id } else { "unknown" }
$pkgNames = @()
if ($cfgJson.client) {
  $pkgNames = @($cfgJson.client | ForEach-Object { $_.client_info.android_client_info.package_name } | Where-Object { $_ })
}
if ($pkgNames -notcontains "com.mvisosky.briscola") {
  Write-Warning "google-services.$FirebaseEnv.json ($projectId) does not list package 'com.mvisosky.briscola' (found: $($pkgNames -join ', '))."
}

# Strip first so re-applying is 100% idempotent.
Strip-Overlay

Copy-Item -Force $resolvedConfig $buildGoogleServices

# 1. Patch settings.gradle (declare plugin versions inside pluginManagement.plugins).
$settingsText = Get-Content -Raw $settingsGradle
$settingsBlock = @"
        // BEGIN BRISCOLA-FIREBASE
        id 'com.google.gms.google-services' version '$GOOGLE_SERVICES_VERSION'
        id 'com.google.firebase.crashlytics' version '$CRASHLYTICS_GRADLE_VERSION'
        // END BRISCOLA-FIREBASE
"@
$settingsPattern = "(?ms)(pluginManagement\s*\{.*?plugins\s*\{.*?)(\r?\n[ \t]*\})"
if ($settingsText -notmatch $settingsPattern) {
  throw "Could not locate pluginManagement.plugins block in '$settingsGradle'."
}
$settingsText = [regex]::Replace($settingsText, $settingsPattern, "`$1`r`n$settingsBlock`$2", 1)
Write-Utf8NoBom $settingsGradle $settingsText

# 2. Patch build.gradle (apply plugins, add BoM + Crashlytics/NDK/Analytics deps, configure NDK symbol flag).
$buildText = Get-Content -Raw $buildGradle

$pluginsBlock = @"
    // BEGIN BRISCOLA-FIREBASE-PLUGINS
    id 'com.google.gms.google-services'
    id 'com.google.firebase.crashlytics'
    // END BRISCOLA-FIREBASE-PLUGINS
"@
$pluginsPattern = "(?ms)(^plugins\s*\{.*?)(\r?\n\})"
if ($buildText -notmatch $pluginsPattern) {
  throw "Could not locate plugins block in '$buildGradle'."
}
$buildText = [regex]::Replace($buildText, $pluginsPattern, "`$1`r`n$pluginsBlock`$2", 1)

$depsBlock = @"
    // BEGIN BRISCOLA-FIREBASE-DEPS
    implementation platform('com.google.firebase:firebase-bom:$FIREBASE_BOM_VERSION')
    implementation 'com.google.firebase:firebase-crashlytics'
    implementation 'com.google.firebase:firebase-crashlytics-ndk'
    implementation 'com.google.firebase:firebase-analytics'
    // END BRISCOLA-FIREBASE-DEPS
"@
$depsPattern = "(?ms)(^dependencies\s*\{.*?)(\r?\n\})"
if ($buildText -notmatch $depsPattern) {
  throw "Could not locate dependencies block in '$buildGradle'."
}
$buildText = [regex]::Replace($buildText, $depsPattern, "`$1`r`n$depsBlock`$2", 1)

$ndkBlock = @"
            // BEGIN BRISCOLA-FIREBASE-NDK
            firebaseCrashlytics {
                // Godot's prebuilt godot-lib AAR bundles stripped .so files without externalNativeBuild.
                nativeSymbolUploadEnabled false
            }
            // END BRISCOLA-FIREBASE-NDK
"@
$releasePattern = "(?ms)(buildTypes\s*\{.*?release\s*\{.*?)(\r?\n[ \t]{8}\})"
if ($buildText -notmatch $releasePattern) {
  throw "Could not locate android.buildTypes.release block in '$buildGradle'."
}
$buildText = [regex]::Replace($buildText, $releasePattern, "`$1`r`n$ndkBlock`$2", 1)

if ($FirebaseEnv -eq "test") {
  $versionBlock = @"
            // BEGIN BRISCOLA-FIREBASE-VERSION
            versionNameSuffix "-test"
            // END BRISCOLA-FIREBASE-VERSION
"@
  $standardPattern = "(?ms)(productFlavors\s*\{.*?standard\s*\{.*?)(\r?\n[ \t]{8}\})"
  if ($buildText -notmatch $standardPattern) {
    throw "Could not locate android.productFlavors.standard block in '$buildGradle'."
  }
  $buildText = [regex]::Replace($buildText, $standardPattern, "`$1`r`n$versionBlock`$2", 1)
}

Write-Utf8NoBom $buildGradle $buildText

# 3. Copy BriscolaCrashlyticsPlugin.java.
New-Item -ItemType Directory -Force $pluginDestDir | Out-Null
Copy-Item -Force $pluginSrc $pluginDest

# 4. Register Godot Android Plugin v2, disable Ad ID collection, and strip AD_ID permission in base src/main/AndroidManifest.xml.
$manifestText = Get-Content -Raw $manifestFile
$manifestBlock = @"
        <!-- BEGIN BRISCOLA-FIREBASE -->
        <meta-data
            android:name="org.godotengine.plugin.v2.BriscolaCrashlytics"
            android:value="com.godot.game.BriscolaCrashlyticsPlugin" />
        <meta-data
            android:name="google_analytics_adid_collection_enabled"
            android:value="false" />
        <!-- END BRISCOLA-FIREBASE -->
"@
if ($manifestText -notmatch "(?ms)</application>") {
  throw "Could not locate </application> in '$manifestFile'."
}
$manifestText = [regex]::Replace($manifestText, "([ \t]*</application>)", "$manifestBlock`r`n`$1", 1)

$permsBlock = @"
    <!-- BEGIN BRISCOLA-FIREBASE-PERMS -->
    <uses-permission
        android:name="com.google.android.gms.permission.AD_ID"
        tools:node="remove" />
    <!-- END BRISCOLA-FIREBASE-PERMS -->
"@
if ($manifestText -notmatch "(?ms)</manifest>") {
  throw "Could not locate </manifest> in '$manifestFile'."
}
$manifestText = [regex]::Replace($manifestText, "([ \t]*</manifest>)", "$permsBlock`r`n`$1", 1)
Write-Utf8NoBom $manifestFile $manifestText

$suffixNote = if ($FirebaseEnv -eq "test") { ", versionNameSuffix=-test" } else { "" }
Write-Host "Firebase Crashlytics + Analytics overlay applied to android/build/ (env=$FirebaseEnv, project_id=$projectId$suffixNote)."
