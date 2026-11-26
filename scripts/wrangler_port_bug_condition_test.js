/**
 * Bug Condition Exploration Test — Wrangler Duplicate --port Flag
 *
 * Property 1: Bug Condition — No Duplicate `--port` Flag
 *
 * This test encodes the EXPECTED behavior: the composed wrangler command
 * should contain `--port` exactly once.
 *
 * On UNFIXED code, this test FAILS — that failure IS the proof the bug exists.
 * The counterexample: "wrangler dev --port 8788 --port 8788 --test-scheduled"
 * causes wrangler to exit 1 with:
 *   "The argument '--port' expects a single value, but received multiple: [8788,8788]"
 *
 * After the fix ("wrangler dev" instead of "wrangler dev --port 8788"),
 * this same test PASSES, confirming the fix works.
 *
 * Validates: Requirements 1.1, 1.2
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
 * @param {string} callerArgs   - Args after `npm run dev --`, e.g. "--port 8788 --test-scheduled"
 * @returns {string} The composed command string wrangler actually receives.
 */
function simulateNpmAppend(scriptValue, callerArgs) {
  if (!callerArgs || callerArgs.trim() === '') {
    return scriptValue;
  }
  return `${scriptValue} ${callerArgs.trim()}`;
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

const devScript = pkg.scripts && pkg.scripts.dev;
if (!devScript) {
  console.error('FATAL: package.json has no scripts.dev field');
  process.exit(1);
}

console.log('--- Bug Condition Exploration Test ---');
console.log(`Package: ${pkgPath}`);
console.log(`scripts.dev = "${devScript}"`);
console.log('');

// ---------------------------------------------------------------------------
// Step 1: Confirm the hardcoded --port flag is present in the script
// (This check PASSES on unfixed code — it documents the defect precondition.)
// ---------------------------------------------------------------------------

const scriptContainsPort = devScript.includes('--port');
console.log(`[CHECK] scripts.dev contains "--port": ${scriptContainsPort}`);
if (!scriptContainsPort) {
  console.log(
    '  → scripts.dev does NOT contain "--port".',
    'The bug precondition is not present — the script may already be fixed.'
  );
}

// ---------------------------------------------------------------------------
// Step 2: Simulate CI invocation
// npm run dev -- --port 8788 --test-scheduled
// npm appends "--port 8788 --test-scheduled" to "wrangler dev --port 8788"
// ---------------------------------------------------------------------------

const CI_CALLER_ARGS = '--port 8788 --test-scheduled';
const composedCommand = simulateNpmAppend(devScript, CI_CALLER_ARGS);

console.log('');
console.log(`[SIMULATE] npm run dev -- ${CI_CALLER_ARGS}`);
console.log(`  Composed command: "${composedCommand}"`);

// ---------------------------------------------------------------------------
// Step 3: Count --port occurrences and assert === 1
// EXPECTED on UNFIXED code: count is 2 → ASSERTION FAILS → bug is confirmed
// ---------------------------------------------------------------------------

const portCount = countOccurrences(composedCommand, '--port');
console.log(`  "--port" occurrences: ${portCount}`);
console.log('');

// Also exercise countOccurrences with a few property-style inputs that all
// trigger the bug condition (callerArgs contains --port).
const bugConditionCases = [
  { callerArgs: '--port 8788 --test-scheduled', expectedCount: 1 },
  { callerArgs: '--port 8789',                  expectedCount: 1 },
  { callerArgs: '--port 1234',                  expectedCount: 1 },
  { callerArgs: '--port 0',                     expectedCount: 1 },
  { callerArgs: '--port 65535',                 expectedCount: 1 },
];

let failures = 0;

for (const { callerArgs, expectedCount } of bugConditionCases) {
  const cmd = simulateNpmAppend(devScript, callerArgs);
  const count = countOccurrences(cmd, '--port');
  const pass = count === expectedCount;

  if (!pass) {
    failures++;
    console.error(
      `[FAIL] callerArgs="${callerArgs}" → composed="${cmd}" → ` +
      `"--port" occurrences=${count}, expected=${expectedCount}`
    );
  } else {
    console.log(
      `[PASS] callerArgs="${callerArgs}" → "--port" occurrences=${count}`
    );
  }
}

console.log('');

if (failures > 0) {
  console.error(
    `BUG CONFIRMED: ${failures} case(s) failed — the composed command contains` +
    ' "--port" more than once, which causes wrangler to exit 1 with:'
  );
  console.error(
    '  "The argument \'--port\' expects a single value, but received multiple: [8788,8788]"'
  );
  console.error('');
  console.error(
    `Counterexample: "${simulateNpmAppend(devScript, '--port 8788 --test-scheduled')}"`
  );
  console.error(
    '  → "--port" appears twice in the composed command.'
  );
  console.error('');
  console.error('Fix: remove "--port 8788" from scripts.dev in package.json.');
  process.exit(1);
} else {
  console.log(
    'All cases passed — the script does NOT produce duplicate "--port" flags.'
  );
  console.log('(This output means the fix has been applied and is correct.)');
  process.exit(0);
}
