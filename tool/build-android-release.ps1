param(
  [string]$Flutter = 'flutter',
  [string]$AndroidClientId = '1054343487948-v3u90fo5nmbrk4hn7ss2gnrg601phkuv.apps.googleusercontent.com',
  [string]$ServerClientId = '1054343487948-g6b3fp20ooq86agro7nsb129oqr9df82.apps.googleusercontent.com'
)

$ErrorActionPreference = 'Stop'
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

  & $Flutter build apk --release --no-pub --target-platform android-arm64 --split-per-abi --android-skip-build-dependency-validation `
    --dart-define=APP_ENV=production `
    --dart-define=ENABLE_MOCK_MODE=false `
    --dart-define="APP_VERSION=$version" `
    --dart-define="RELEASE_BUILD_NUMBER=$buildNumber" `
    --dart-define="GOOGLE_ANDROID_CLIENT_ID=$AndroidClientId" `
    --dart-define="GOOGLE_SERVER_CLIENT_ID=$ServerClientId"
  if ($LASTEXITCODE -ne 0) { throw 'Android release build failed' }
} finally {
  Pop-Location
}
