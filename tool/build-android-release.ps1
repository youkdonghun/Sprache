param(
  [string]$Flutter = 'flutter',
  [string]$AndroidClientId = '1054343487948-v3u90fo5nmbrk4hn7ss2gnrg601phkuv.apps.googleusercontent.com',
  [string]$ServerClientId = '1054343487948-g6b3fp20ooq86agro7nsb129oqr9df82.apps.googleusercontent.com',
  [string]$ExpectedCertificateSha256 = '0d9cfd91413f00145a9e5dbff64056a647a5f0f51736323aebfe44a5378b4e68',
  [switch]$AllowUnregisteredSigner,
  [switch]$MigrationExportOnly
)

$ErrorActionPreference = 'Stop'
if ($MigrationExportOnly -and -not $AllowUnregisteredSigner) {
  throw 'The migration-only backup build requires -AllowUnregisteredSigner'
}
$client = (Resolve-Path (Join-Path $PSScriptRoot '../apps/client')).Path
$registrant = Join-Path $client 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java'
$versionLine = Select-String -LiteralPath (Join-Path $client 'pubspec.yaml') -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)'
if ($versionLine.Count -ne 1) { throw 'Expected one app version in pubspec.yaml' }
$version = $versionLine.Matches[0].Groups[1].Value
$buildNumber = $versionLine.Matches[0].Groups[2].Value
foreach ($clientId in @($AndroidClientId, $ServerClientId)) {
  if ($clientId -notmatch '^[0-9]+-[a-z0-9]+\.apps\.googleusercontent\.com$') {
    throw 'A valid Android and server Google OAuth client ID is required'
  }
}

Push-Location $client
try {
  & $Flutter pub get --enforce-lockfile
  if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' }

  # Flutter 3.50 can list the dev-only integration_test plugin in this generated
  # Java file even though the release Java classpath excludes that plugin.
  $source = Get-Content -LiteralPath $registrant -Raw
  $testPlugin = '(?m)^    try \{\r?\n      flutterEngine\.getPlugins\(\)\.add\(new dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin\(\)\);\r?\n    \} catch \(Exception e\) \{\r?\n      Log\.e\(TAG, "Error registering plugin integration_test, dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin", e\);\r?\n    \}\r?\n'
  $releaseSource = [regex]::Replace($source, $testPlugin, '')
  if ($source -ne $releaseSource) {
    Set-Content -LiteralPath $registrant -Value $releaseSource -NoNewline
  }
  if ($releaseSource.Contains('dev.flutter.plugins.integration_test.IntegrationTestPlugin')) {
    throw 'integration_test is still registered in the release Java source'
  }

  $buildArgs = @(
    'build', 'apk', '--release', '--no-pub', '--target-platform', 'android-arm64',
    '--split-per-abi', '--android-skip-build-dependency-validation',
    '--dart-define=APP_ENV=production',
    '--dart-define=ENABLE_MOCK_MODE=false',
    "--dart-define=APP_VERSION=$version",
    "--dart-define=RELEASE_BUILD_NUMBER=$buildNumber",
    "--dart-define=GOOGLE_ANDROID_CLIENT_ID=$AndroidClientId",
    "--dart-define=GOOGLE_SERVER_CLIENT_ID=$ServerClientId"
  )
  if ($MigrationExportOnly) {
    $buildArgs += '--dart-define=SPRACHE_MIGRATION_EXPORT_ONLY=true'
  }
  & $Flutter @buildArgs
  if ($LASTEXITCODE -ne 0) { throw 'Android release build failed' }

  $sdk = @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME, (Join-Path $env:LOCALAPPDATA 'Android/Sdk')) |
    Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
    Select-Object -First 1
  if (-not $sdk) { throw 'Android SDK is required to verify the APK signature' }
  $apksigner = Get-ChildItem -LiteralPath (Join-Path $sdk 'build-tools') -Directory |
    Sort-Object { [version]$_.Name } -Descending |
    ForEach-Object { Join-Path $_.FullName 'apksigner.bat' } |
    Where-Object { Test-Path -LiteralPath $_ } |
    Select-Object -First 1
  if (-not $apksigner) { throw 'apksigner was not found in Android SDK build-tools' }
  if (-not $env:JAVA_HOME -and (Test-Path -LiteralPath 'D:/android studio/jbr')) {
    $env:JAVA_HOME = 'D:/android studio/jbr'
  }
  $apk = Join-Path $client 'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk'
  $signingOutput = & $apksigner verify --verbose --print-certs $apk
  if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed' }
  $fingerprint = [regex]::Match(($signingOutput -join "`n"), 'certificate SHA-256 digest:\s*([a-f0-9]{64})').Groups[1].Value
  if (-not $fingerprint) { throw 'Could not read the APK signing certificate' }
  if ($fingerprint -ne $ExpectedCertificateSha256.ToLowerInvariant()) {
    $message = "APK signer $fingerprint does not match the Google-registered certificate $ExpectedCertificateSha256"
    if (-not $AllowUnregisteredSigner) { throw $message }
    Write-Warning $message
  }
} finally {
  Pop-Location
}
