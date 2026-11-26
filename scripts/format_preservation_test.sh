#!/usr/bin/env bash
# Preservation Property Test — dart-format-ci-fix
# Validates: Requirements 3.1
#
# Property 2: Preservation
# For every Dart source file under lib/ and test/ that is NOT one of the 6
# known-bad files, `dart format --output=none --set-exit-if-changed <file>`
# MUST exit with code 0.  This test is run on UNFIXED code to confirm that
# the baseline is clean and that a future fix must not accidentally break any
# of these files.
#
# EXPECTED OUTCOME (unfixed code)  : PASS — all clean files already conform.
# EXPECTED OUTCOME (after fix)     : PASS — clean files are still untouched.
#
# Implementation note: dart format is called once with all clean files at once
# (batch mode) for efficiency. If any single file among them has a formatting
# violation the command exits non-zero and reports the offending file(s).

set -uo pipefail

# --- The 6 files that are intentionally NOT checked here ---
KNOWN_BAD=(
  "lib/firebase/firebase_api.dart"
  "lib/mapbox_config.dart"
  "lib/screens/customer_screens.dart"
  "lib/state.dart"
  "test/app_smoke_test.dart"
  "test/search_filters_test.dart"
)

# Helper: return 0 if the given path is in KNOWN_BAD, 1 otherwise
is_known_bad() {
  local target="$1"
  for bad in "${KNOWN_BAD[@]}"; do
    if [[ "$bad" == "$target" ]]; then
      return 0
    fi
  done
  return 1
}

echo "=== Preservation Property Test ==="
echo "Checking that all Dart files outside the 6 known-bad files pass dart format..."
echo ""

CLEAN_FILES=()
SKIPPED=0

# Collect all clean dart files (all under lib/ and test/, minus KNOWN_BAD)
while IFS= read -r -d '' filepath; do
  rel="${filepath#./}"
  if is_known_bad "$rel"; then
    SKIPPED=$(( SKIPPED + 1 ))
  else
    CLEAN_FILES+=("$rel")
  fi
done < <(find lib test -name "*.dart" -print0 | sort -z)

echo "Clean files to check (${#CLEAN_FILES[@]} files):"
for f in "${CLEAN_FILES[@]}"; do
  echo "  - $f"
done
echo "Skipped (known-bad): $SKIPPED files"
echo ""

# Run dart format on all clean files in one batch invocation
dart format --output=none --set-exit-if-changed "${CLEAN_FILES[@]}"
FORMAT_EXIT=$?

echo ""
if [[ "$FORMAT_EXIT" -eq 0 ]]; then
  echo "PASS — All ${#CLEAN_FILES[@]} clean files conform to dart format (exit 0). Baseline preserved."
  exit 0
else
  echo "FAIL — dart format reports violations (exit $FORMAT_EXIT) in one or more clean files."
  echo "       Preservation property violated."
  exit 1
fi
