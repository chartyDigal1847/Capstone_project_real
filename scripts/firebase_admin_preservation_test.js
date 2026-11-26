/**
 * Property 2: Preservation — Unaffected Scripts and Non-Anchor Lines Remain Identical
 * **Validates: Requirements 3.1, 3.2, 3.3, 3.4**
 *
 * Purpose
 * -------
 * This test establishes a byte-level / line-level baseline of `scripts/` on UNFIXED
 * code and asserts two preservation invariants:
 *
 *   P2a — For every file in `scripts/` NOT in the 7-affected set, the file's content
 *         is byte-identical to the baseline captured at first run.
 *
 *   P2b — For each of the 7 affected scripts, every line EXCEPT the single
 *         `createRequire` anchor line is byte-identical to the baseline.
 *         Exactly one line per file is allowed to differ (the anchor line).
 *
 * Usage
 * -----
 *   Phase 1  — Run on UNFIXED code.
 *              The test writes a snapshot file (`preservation_baseline.json`) to
 *              `scripts/` and asserts the trivial invariant (content equals itself).
 *              Expected outcome: PASS — baseline established.
 *
 *   Phase 2  — Run AGAIN on FIXED code (after task 3.1 edits the 7 scripts).
 *              The test reads the previously saved snapshot and asserts:
 *                • Unaffected files are byte-identical to the baseline.
 *                • Each of the 7 affected scripts has exactly 1 changed line
 *                  (the anchor) and all other lines are byte-identical.
 *              Expected outcome: PASS — confirming no regressions.
 *
 * The test is INTENTIONALLY a pure Node.js script (no external test framework)
 * to avoid any additional install step and to match the style of the other smoke
 * scripts in this directory.
 */

"use strict";

const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

const SCRIPTS_DIR = __dirname;

/** The 7 scripts whose createRequire anchor line will be changed by the fix. */
const AFFECTED_FILES = new Set([
  "firestore_access_smoke.cjs",
  "callable_authorization_unit_smoke.cjs",
  "callable_authorization_smoke.cjs",
  "backfill_search_smoke.cjs",
  "cleanup_media_smoke.cjs",
  "backfill_search_fields.cjs",
  "remove_unsplash_catalog_images.cjs",
]);

/** The broken anchor string that appears in the 7 affected scripts on unfixed code. */
const BROKEN_ANCHOR = '"../functions/package.json"';

/** The corrected anchor string that will be present after the fix. */
const FIXED_ANCHOR = '"./package.json"';

/** Files that must remain byte-identical (tracked explicitly as an extra assertion). */
const MANIFEST_FILES = ["package.json", "package-lock.json"];

/**
 * Spec-workflow artifact files created/modified by THIS bugfix workflow itself
 * (task 1 writes the exploration test; task 3.2 legitimately rewrites its anchor
 * to the fixed "./package.json" so it can verify the fix). These are not
 * production code and are EXPECTED to differ from the baseline, so they are
 * excluded from the P2a "unaffected files" byte-identity check.
 *
 * firebase_admin_preservation_test.js is itself excluded: any task-3.3 scoping
 * fix necessarily edits this very file, changing its own hash.
 */
const WORKFLOW_ARTIFACT_FILES = new Set([
  "firebase_admin_anchor_bug_test.js",
  "firebase_admin_preservation_test.js",
  "wrangler_port_preservation_test.js",
  "wrangler_port_bug_condition_test.js",
]);

/** Path where the snapshot is persisted so Phase 2 can read it. */
const SNAPSHOT_FILE = path.join(SCRIPTS_DIR, "preservation_baseline.json");

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/**
 * Returns the SHA-256 hex digest of a Buffer / string.
 * @param {Buffer|string} content
 * @returns {string}
 */
function sha256(content) {
  return crypto.createHash("sha256").update(content).digest("hex");
}

/**
 * Reads all plain files directly under `scriptsDir` (non-recursive).
 * Returns an array of base-names, sorted for determinism.
 * @returns {string[]}
 */
function listScriptFiles() {
  return fs
    .readdirSync(SCRIPTS_DIR, { withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => entry.name)
    .sort();
}

/**
 * Builds a snapshot object for a single file.
 * @param {string} fileName  base-name of the file
 * @returns {{ hash: string, lines: string[] }}
 */
function snapshotFile(fileName) {
  const fullPath = path.join(SCRIPTS_DIR, fileName);
  const rawContent = fs.readFileSync(fullPath); // Buffer (byte-exact)
  const textContent = rawContent.toString("utf8");
  return {
    hash: sha256(rawContent),
    lines: textContent.split("\n"),
  };
}

// ---------------------------------------------------------------------------
// Phase detection
// ---------------------------------------------------------------------------

const isFirstRun = !fs.existsSync(SNAPSHOT_FILE);

// ---------------------------------------------------------------------------
// Phase 1 — Capture baseline on UNFIXED code
// ---------------------------------------------------------------------------

if (isFirstRun) {
  console.log("Phase 1: Capturing preservation baseline on UNFIXED code …\n");

  const allFiles = listScriptFiles();
  const baseline = {};

  for (const fileName of allFiles) {
    // Skip the snapshot file itself (it doesn't exist yet, but guard anyway).
    if (fileName === path.basename(SNAPSHOT_FILE)) continue;

    baseline[fileName] = snapshotFile(fileName);
  }

  // -------------------------------------------------------------------------
  // P2a — Trivial baseline assertion: each file's hash equals itself.
  //       (Proves the baseline capture is internally consistent.)
  // -------------------------------------------------------------------------
  console.log("P2a — Verifying unaffected files are self-consistent in baseline …");
  let p2aCount = 0;
  for (const fileName of allFiles) {
    if (AFFECTED_FILES.has(fileName)) continue;
    if (fileName === path.basename(SNAPSHOT_FILE)) continue;

    const snap = baseline[fileName];
    const reHash = sha256(fs.readFileSync(path.join(SCRIPTS_DIR, fileName)));
    assert.equal(
      reHash,
      snap.hash,
      `P2a FAIL: ${fileName} hash mismatch during baseline capture (filesystem race?)`
    );
    p2aCount++;
  }
  console.log(`  ✓ ${p2aCount} unaffected file(s) are internally consistent.\n`);

  // -------------------------------------------------------------------------
  // P2b — For each affected file: confirm it currently has EXACTLY the broken
  //       anchor string (proves the test is scoped to the right line) and that
  //       its line snapshot is self-consistent.
  // -------------------------------------------------------------------------
  console.log("P2b — Verifying 7 affected files contain the broken anchor …");
  for (const fileName of AFFECTED_FILES) {
    const snap = baseline[fileName];
    if (!snap) {
      throw new Error(`P2b FAIL: Expected affected file not found in scripts/: ${fileName}`);
    }

    // The file must contain the broken anchor on exactly one line.
    const anchorLines = snap.lines.filter((line) => line.includes(BROKEN_ANCHOR));
    assert.equal(
      anchorLines.length,
      1,
      `P2b FAIL: ${fileName} should contain exactly 1 line with ${BROKEN_ANCHOR}, ` +
        `found ${anchorLines.length}`
    );

    // The broken anchor must NOT already be replaced.
    const fixedLines = snap.lines.filter((line) => line.includes(FIXED_ANCHOR));
    assert.equal(
      fixedLines.length,
      0,
      `P2b FAIL: ${fileName} already contains the fixed anchor — this is FIXED code, ` +
        `not unfixed code. Re-run after reverting the fix.`
    );

    console.log(
      `  ✓ ${fileName}: anchor line = "${anchorLines[0].trim()}"`
    );
  }
  console.log();

  // -------------------------------------------------------------------------
  // Manifest files — capture explicit hashes for package.json / package-lock.json.
  // -------------------------------------------------------------------------
  console.log("Manifest — Capturing package.json and package-lock.json hashes …");
  for (const fileName of MANIFEST_FILES) {
    const snap = baseline[fileName];
    if (!snap) {
      throw new Error(`Manifest FAIL: ${fileName} not found in scripts/ — cannot establish baseline.`);
    }
    console.log(`  ✓ ${fileName}: ${snap.hash}`);
  }
  console.log();

  // -------------------------------------------------------------------------
  // Persist the baseline for Phase 2.
  // -------------------------------------------------------------------------
  fs.writeFileSync(SNAPSHOT_FILE, JSON.stringify(baseline, null, 2), "utf8");
  console.log(`Baseline saved → ${SNAPSHOT_FILE}`);
  console.log("\nPhase 1 PASSED — baseline established on unfixed code.");
  console.log("Re-run this test after applying the fix (task 3.1) to verify preservation.\n");

} else {
  // -------------------------------------------------------------------------
  // Phase 2 — Verify preservation after the fix has been applied.
  // -------------------------------------------------------------------------
  console.log("Phase 2: Verifying preservation invariants against saved baseline …\n");

  const baseline = JSON.parse(fs.readFileSync(SNAPSHOT_FILE, "utf8"));

  let failures = 0;

  // -------------------------------------------------------------------------
  // P2a — All unaffected files must be byte-identical to baseline.
  // -------------------------------------------------------------------------
  console.log("P2a — Checking unaffected files are byte-identical …");
  let p2aCount = 0;
  const allFiles = listScriptFiles();

  for (const fileName of allFiles) {
    if (AFFECTED_FILES.has(fileName)) continue;
    if (fileName === path.basename(SNAPSHOT_FILE)) continue;
    // Skip spec-workflow artifact files that are expected to change between phases.
    if (WORKFLOW_ARTIFACT_FILES.has(fileName)) continue;

    const currentHash = sha256(fs.readFileSync(path.join(SCRIPTS_DIR, fileName)));
    const baselineSnap = baseline[fileName];

    if (!baselineSnap) {
      // New file added after baseline — not a preservation violation.
      console.log(`  ? ${fileName}: not in baseline (new file — skipping)`);
      continue;
    }

    if (currentHash !== baselineSnap.hash) {
      console.error(
        `  ✗ P2a FAIL: ${fileName} has changed (expected ${baselineSnap.hash}, got ${currentHash})`
      );
      failures++;
    } else {
      console.log(`  ✓ ${fileName}`);
      p2aCount++;
    }
  }
  console.log(`  ${p2aCount} unaffected file(s) are byte-identical to baseline.\n`);

  // -------------------------------------------------------------------------
  // P2b — Each affected file: exactly 1 changed line (the anchor), all others
  //       byte-identical to baseline.
  // -------------------------------------------------------------------------
  console.log("P2b — Checking 7 affected files have exactly 1 changed line …");

  for (const fileName of AFFECTED_FILES) {
    const fullPath = path.join(SCRIPTS_DIR, fileName);
    const baselineSnap = baseline[fileName];

    if (!baselineSnap) {
      console.error(`  ✗ P2b FAIL: ${fileName} not found in baseline`);
      failures++;
      continue;
    }

    const currentLines = fs.readFileSync(fullPath, "utf8").split("\n");
    const baselineLines = baselineSnap.lines;

    // Line count must be unchanged (we're not adding or removing lines).
    if (currentLines.length !== baselineLines.length) {
      console.error(
        `  ✗ P2b FAIL: ${fileName} line count changed ` +
          `(baseline ${baselineLines.length}, current ${currentLines.length})`
      );
      failures++;
      continue;
    }

    // Identify changed lines.
    const changedIndices = [];
    for (let i = 0; i < baselineLines.length; i++) {
      if (currentLines[i] !== baselineLines[i]) changedIndices.push(i);
    }

    if (changedIndices.length !== 1) {
      console.error(
        `  ✗ P2b FAIL: ${fileName} has ${changedIndices.length} changed line(s), expected exactly 1. ` +
          `Changed line numbers (0-based): [${changedIndices.join(", ")}]`
      );
      // Print a diff for diagnostics.
      for (const idx of changedIndices) {
        console.error(`    Line ${idx + 1}:`);
        console.error(`      baseline: ${baselineLines[idx]}`);
        console.error(`      current:  ${currentLines[idx]}`);
      }
      failures++;
      continue;
    }

    // The single changed line must be the anchor line.
    const changedIdx = changedIndices[0];
    const baselineLine = baselineLines[changedIdx];
    const currentLine = currentLines[changedIdx];

    // Baseline line must contain the broken anchor.
    if (!baselineLine.includes(BROKEN_ANCHOR)) {
      console.error(
        `  ✗ P2b FAIL: ${fileName} line ${changedIdx + 1} changed but is NOT the anchor line.\n` +
          `    baseline: ${baselineLine}\n` +
          `    current:  ${currentLine}`
      );
      failures++;
      continue;
    }

    // Current line must contain the fixed anchor.
    if (!currentLine.includes(FIXED_ANCHOR)) {
      console.error(
        `  ✗ P2b FAIL: ${fileName} anchor line was changed but does NOT contain the fixed anchor.\n` +
          `    expected to contain: ${FIXED_ANCHOR}\n` +
          `    current line:        ${currentLine}`
      );
      failures++;
      continue;
    }

    // All other lines must be byte-identical.
    let allOtherLinesIdentical = true;
    for (let i = 0; i < baselineLines.length; i++) {
      if (i === changedIdx) continue;
      if (currentLines[i] !== baselineLines[i]) {
        console.error(
          `  ✗ P2b FAIL: ${fileName} line ${i + 1} unexpectedly changed:\n` +
            `    baseline: ${baselineLines[i]}\n` +
            `    current:  ${currentLines[i]}`
        );
        failures++;
        allOtherLinesIdentical = false;
      }
    }

    if (allOtherLinesIdentical) {
      console.log(
        `  ✓ ${fileName}: exactly 1 anchor line changed (line ${changedIdx + 1})`
      );
    }
  }

  console.log();

  // -------------------------------------------------------------------------
  // Manifest — package.json and package-lock.json must be byte-identical.
  // -------------------------------------------------------------------------
  console.log("Manifest — Verifying package.json and package-lock.json are unchanged …");
  for (const fileName of MANIFEST_FILES) {
    const fullPath = path.join(SCRIPTS_DIR, fileName);
    const currentHash = sha256(fs.readFileSync(fullPath));
    const baselineSnap = baseline[fileName];

    if (!baselineSnap) {
      console.error(`  ✗ Manifest FAIL: ${fileName} not found in baseline`);
      failures++;
      continue;
    }

    if (currentHash !== baselineSnap.hash) {
      console.error(
        `  ✗ Manifest FAIL: ${fileName} changed (expected ${baselineSnap.hash}, got ${currentHash})`
      );
      failures++;
    } else {
      console.log(`  ✓ ${fileName}`);
    }
  }

  console.log();

  if (failures > 0) {
    console.error(`Phase 2 FAILED — ${failures} preservation violation(s) detected.`);
    process.exitCode = 1;
  } else {
    console.log("Phase 2 PASSED — all preservation invariants hold after the fix.");
  }
}
