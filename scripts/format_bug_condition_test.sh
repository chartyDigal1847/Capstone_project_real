#!/usr/bin/env bash
# Bug Condition Exploration Test — dart-format-ci-fix
# Validates: Requirements 1.1
#
# Property 1: Bug Condition
# Asserts that `dart format --set-exit-if-changed` exits with code 0 for the
# six affected files. On UNFIXED code this test FAILS (exit 1 from dart format),
# which is the expected outcome and confirms the bug exists. After the fix is
# applied this same test PASSES (exit 0), confirming the bug is resolved.
#
# EXPECTED OUTCOME on unfixed code: FAIL (exit code 1) — proves bug exists.
# EXPECTED OUTCOME on fixed code  : PASS (exit code 0) — proves bug is fixed.

set -euo pipefail

AFFECTED_FILES=(
  "lib/firebase/firebase_api.dart"
  "lib/mapbox_config.dart"
  "lib/screens/customer_screens.dart"
  "lib/state.dart"
  "test/app_smoke_test.dart"
  "test/search_filters_test.dart"
)

echo "=== Bug Condition Exploration Test ==="
echo "Running dart format check on 6 affected files..."
echo ""

dart format \
  --output=none \
  --set-exit-if-changed \
  "${AFFECTED_FILES[@]}"

FORMAT_EXIT=$?

if [ "$FORMAT_EXIT" -eq 0 ]; then
  echo ""
  echo "PASS — dart format reports no changes (exit 0). Bug is fixed."
  exit 0
else
  echo ""
  echo "FAIL — dart format reports violations (exit $FORMAT_EXIT). Bug condition confirmed."
  echo "Counterexamples (files with formatting violations):"
  for f in "${AFFECTED_FILES[@]}"; do
    echo "  - $f"
  done
  exit 1
fi
