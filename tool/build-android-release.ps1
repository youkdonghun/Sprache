param(
  [string]$Flutter = 'flutter'
)

$ErrorActionPreference = 'Stop'
$client = (Resolve-Path (Join-Path $PSScriptRoot '../apps/client')).Path
$registrant = Join-Path $client 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java'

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

  & $Flutter build apk --release --no-pub --target-platform android-arm64 --split-per-abi --android-skip-build-dependency-validation
  if ($LASTEXITCODE -ne 0) { throw 'Android release build failed' }
} finally {
  Pop-Location
}
