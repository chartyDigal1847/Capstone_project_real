# Preservation Property Test — dart-format-ci-fix
# Validates: Requirements 3.1
#
# Property 2: Preservation
# For every Dart source file under lib/ and test/ that is NOT one of the 6
# known-bad files, `dart format --output=none --set-exit-if-changed <file>`
# MUST exit with code 0. This test is run on UNFIXED code to confirm that
# the baseline is clean, and re-run after the fix to confirm no regressions.
#
# EXPECTED OUTCOME (unfixed code): PASS - all clean files already conform.
# EXPECTED OUTCOME (after fix)    : PASS - clean files are still untouched.
#
# Usage: pwsh -File scripts/format_preservation_test.ps1

$ErrorActionPreference = "Stop"
Set-Location -Path (Join-Path $PSScriptRoot "..")

$KNOWN_BAD = @(
  "lib/firebase/firebase_api.dart",
  "lib/mapbox_config.dart",
  "lib/screens/customer_screens.dart",
  "lib/state.dart",
  "test/app_smoke_test.dart",
  "test/search_filters_test.dart"
)

Write-Host "=== Preservation Property Test ==="
Write-Host "Checking that all Dart files outside the 6 known-bad files pass dart format..."
Write-Host ""

# Collect all Dart files under lib/ and test/, excluding known-bad
$root = (Get-Location).Path
$allDartFiles = Get-ChildItem -Path "lib", "test" -Recurse -Filter "*.dart" |
  ForEach-Object { ($_.FullName -replace [regex]::Escape($root + '\'), '') -replace '\\', '/' } |
  Sort-Object

$cleanFiles = @($allDartFiles | Where-Object { $KNOWN_BAD -notcontains $_ })

Write-Host "Clean files to check ($($cleanFiles.Count) files):"
$cleanFiles | ForEach-Object { Write-Host "  - $_" }
Write-Host "Skipped (known-bad): $($KNOWN_BAD.Count) files"
Write-Host ""

# Run dart format on all clean files in one batch invocation
& dart format --output=none --set-exit-if-changed @cleanFiles
$formatExit = $LASTEXITCODE

Write-Host ""
if ($formatExit -eq 0) {
  Write-Host "PASS - All $($cleanFiles.Count) clean files conform to dart format (exit 0). Baseline preserved."
  exit 0
} else {
  Write-Host "FAIL - dart format reports violations (exit $formatExit) in one or more clean files."
  Write-Host "       Preservation property violated."
  exit 1
}
