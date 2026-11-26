/**
 * Preservation Property Tests — Wrangler Duplicate --port Bugfix
 *
 * Property 2: Preservation — Local Dev Invocation Unchanged
 *
 * These tests verify preservation behavior on the FIXED code and must PASS
 * on fixed code. They confirm the behaviors that are preserved after the fix:
 *   - scripts.dev is "wrangler dev" (no hardcoded --port)
 *   - Non-port caller flags are still passed through cleanly
 *   - typecheck and test scripts are entirely unchanged
 *
 * All test cases use invocations where isBugCondition is FALSE:
 * the caller does NOT pass `--port` through the npm `--` separator.
 *
 * Validates: Requirements 3.1, 3.2
 */

'use strict';

const fs = require('fs');
const path = require('path');

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/**
 * Count non-overlapping occurrences of `needle` in `haystack`.
 * @param {string} haystack
 * @param {string} needle
 * @returns {number}
 */
function countOccurrences(haystack, needle) {
  let count = 0;
  let idx = 0;
  while ((idx = haystack.indexOf(needle, idx)) !== -1) {
    count++;
    idx += needle.length;
  }
  return count;
}

/**
 * Simulate npm argument appending.
 * npm concatenates the script value with the caller-supplied args (from `-- ...`)
 * using a single space, unconditionally — no deduplication.
 *
 * @param {string} scriptValue  - The npm script value, e.g. "wrangler dev --port 8788"
 * @param {string} callerArgs   - Args after `npm run dev --`, or empty string for no extra args
 * @returns {string} The composed command string wrangler actually receives.
 */
function simulateNpmAppend(scriptValue, callerArgs) {
  if (!callerArgs || callerArgs.trim() === '') {
    return scriptValue;
  }
  return `${scriptValue} ${callerArgs.trim()}`;
}

/**
 * Returns true if the caller args contain a `--port` flag.
 * This determines whether the bug condition applies.
 *
 * @param {string} callerArgs
 * @returns {boolean}
 */
function callerPassesPort(callerArgs) {
  if (!callerArgs || callerArgs.trim() === '') return false;
  // Split on whitespace and look for a --port token
  return callerArgs.trim().split(/\s+/).includes('--port');
}

// ---------------------------------------------------------------------------
// Setup — read package.json
// ---------------------------------------------------------------------------

const pkgPath = path.resolve(
  __dirname,
  '..',
  'cloudflare',
  'backend-worker',
  'package.json'
);

let pkg;
try {
  pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
} catch (err) {
  console.error(`FATAL: Could not read package.json at ${pkgPath}`);
  console.error(err.message);
  process.exit(1);
}

const scripts = pkg.scripts;
if (!scripts) {
  console.error('FATAL: package.json has no scripts field');
  process.exit(1);
}

const devScript = scripts.dev;
if (!devScript) {
  console.error('FATAL: package.json has no scripts.dev field');
  process.exit(1);
}

console.log('--- Preservation Property Tests ---');
console.log(`Package: ${pkgPath}`);
console.log(`scripts.dev = "${devScript}"`);
console.log('');

let failures = 0;
let passes = 0;

function assert(condition, label, details) {
  if (condition) {
    console.log(`[PASS] ${label}`);
    passes++;
  } else {
    console.error(`[FAIL] ${label}`);
    if (details) console.error(`       ${details}`);
    failures++;
  }
}

// ---------------------------------------------------------------------------
// Section 1: Concrete preservation checks (bug condition NOT triggered)
//
// After the fix, scripts.dev = "wrangler dev" (no hardcoded --port).
// Preservation means: these invocations still produce VALID wrangler commands,
// with flags passing through unchanged and no duplicate --port possible.
// ---------------------------------------------------------------------------

console.log('=== Section 1: Concrete preservation checks ===');
console.log('');

// 1a. npm run dev  (no extra args)
// Composed: "wrangler dev" — a valid wrangler invocation on the default port
{
  const callerArgs = '';
  const composed = simulateNpmAppend(devScript, callerArgs);
  assert(
    composed === 'wrangler dev',
    'npm run dev (no extra args) → "wrangler dev" (valid invocation, default port)',
    `Got: "${composed}"`
  );
  // Also: no --port occurrence (wrangler uses its built-in default port)
  const portCount = countOccurrences(composed, '--port');
  assert(
    portCount === 0,
    'npm run dev (no extra args) → zero --port occurrences (no hardcoded port)',
    `"--port" count = ${portCount}`
  );
}

// 1b. npm run dev -- --test-scheduled
// Composed: "wrangler dev --test-scheduled" — flag passes through, valid
// Bug condition NOT triggered (caller does not pass --port)
{
  const callerArgs = '--test-scheduled';
  const composed = simulateNpmAppend(devScript, callerArgs);
  assert(
    !callerPassesPort(callerArgs),
    'Precondition: --test-scheduled invocation does NOT trigger bug condition'
  );
  assert(
    composed === 'wrangler dev --test-scheduled',
    'npm run dev -- --test-scheduled → "wrangler dev --test-scheduled" (flag passes through)',
    `Got: "${composed}"`
  );
  const portCount = countOccurrences(composed, '--port');
  assert(
    portCount === 0,
    'npm run dev -- --test-scheduled → zero --port occurrences',
    `"--port" count = ${portCount}`
  );
}

// 1c. npm run dev -- --log-level debug
// Composed: "wrangler dev --log-level debug" — flag passes through, valid
// Bug condition NOT triggered
{
  const callerArgs = '--log-level debug';
  const composed = simulateNpmAppend(devScript, callerArgs);
  assert(
    !callerPassesPort(callerArgs),
    'Precondition: --log-level debug invocation does NOT trigger bug condition'
  );
  assert(
    composed === 'wrangler dev --log-level debug',
    'npm run dev -- --log-level debug → "wrangler dev --log-level debug" (flag passes through)',
    `Got: "${composed}"`
  );
  const portCount = countOccurrences(composed, '--port');
  assert(
    portCount === 0,
    'npm run dev -- --log-level debug → zero --port occurrences',
    `composed="${composed}", "--port" count = ${portCount}`
  );
}

console.log('');

// ---------------------------------------------------------------------------
// Section 2: typecheck and test scripts are entirely unchanged
// ---------------------------------------------------------------------------

console.log('=== Section 2: typecheck and test scripts unchanged ===');
console.log('');

assert(
  scripts.typecheck === 'tsc --noEmit',
  'scripts.typecheck === "tsc --noEmit"',
  `Got: "${scripts.typecheck}"`
);

assert(
  scripts.test === 'vitest run --maxWorkers=1',
  'scripts.test === "vitest run --maxWorkers=1"',
  `Got: "${scripts.test}"`
);

console.log('');

// ---------------------------------------------------------------------------
// Section 3: Property — for all non-port extra-flag sets,
// appending them to the fixed dev script produces a command with --port
// exactly zero times (no hardcoded port in script; caller-only port is clean)
// ---------------------------------------------------------------------------

console.log('=== Section 3: Property — non-port flags produce zero --port occurrences ===');
console.log('');

/**
 * A representative sample of non-port extra-flag sets.
 * In a full PBT framework these would be generated; here we enumerate a
 * comprehensive set covering common wrangler flags and combinations.
 */
const nonPortFlagSets = [
  '',                                     // no extra args
  '--test-scheduled',
  '--log-level debug',
  '--log-level info',
  '--log-level warn',
  '--log-level error',
  '--inspect',
  '--local',
  '--remote',
  '--ip 127.0.0.1',
  '--ip 0.0.0.0',
  '--env staging',
  '--env production',
  '--config wrangler.toml',
  '--test-scheduled --log-level debug',
  '--inspect --log-level info',
  '--local --test-scheduled',
  '--env staging --test-scheduled',
  '--log-level debug --inspect',
  '--test-scheduled --env staging --log-level warn',
];

let propertyFailures = 0;

for (const callerArgs of nonPortFlagSets) {
  // Precondition: caller does not pass --port
  if (callerPassesPort(callerArgs)) {
    // Skip — this would be a caller-only port invocation; different scope
    continue;
  }

  const composed = simulateNpmAppend(devScript, callerArgs);
  const portCount = countOccurrences(composed, '--port');

  // Fixed script has no --port; caller also has no --port → expect 0
  if (portCount !== 0) {
    const label = callerArgs === '' ? '(no extra args)' : callerArgs;
    console.error(
      `[FAIL] callerArgs="${label}" → composed="${composed}" → ` +
      `"--port" count=${portCount}, expected=0`
    );
    propertyFailures++;
  }
}

if (propertyFailures === 0) {
  console.log(
    `[PASS] Property holds for all ${nonPortFlagSets.length} non-port flag combinations`
  );
  console.log(
    '       Appending non-port flags to the fixed dev script always produces zero --port occurrences'
  );
  passes++;
} else {
  failures += propertyFailures;
}

console.log('');

// ---------------------------------------------------------------------------
// Section 4: Structural sanity — dev script starts with "wrangler dev"
// ---------------------------------------------------------------------------

console.log('=== Section 4: Structural sanity ===');
console.log('');

assert(
  devScript.startsWith('wrangler dev'),
  'scripts.dev starts with "wrangler dev"',
  `Got: "${devScript}"`
);

// On fixed code the script should NOT contain --port 8788
const devScriptHasPort = devScript.includes('--port 8788');
assert(
  !devScriptHasPort,
  'scripts.dev does NOT contain "--port 8788" (fix applied)',
  `Got: "${devScript}"`
);
assert(
  devScript === 'wrangler dev',
  'scripts.dev is exactly "wrangler dev" (fix applied — no hardcoded port)',
  `Got: "${devScript}"`
);

console.log('');

// ---------------------------------------------------------------------------
// Final result
// ---------------------------------------------------------------------------

console.log('=== Result ===');
console.log(`Passed: ${passes}, Failed: ${failures}`);
console.log('');

if (failures > 0) {
  console.error(
    `PRESERVATION TESTS FAILED: ${failures} check(s) did not pass.`
  );
  console.error(
    'These tests must pass on both unfixed and fixed code for non-bug-condition invocations.'
  );
  process.exit(1);
} else {
  console.log(
    'All preservation checks passed.'
  );
  console.log(
    'Preservation confirmed: for all invocations where the caller does NOT pass --port,'
  );
  console.log(
    'the fixed dev script produces a valid wrangler command with flags passed through'
  );
  console.log(
    'unchanged, zero --port occurrences, and typecheck/test scripts untouched.'
  );
  process.exit(0);
}
