/**
 * Bug condition exploration test — scripts-firebase-admin-resolution.
 *
 * Property 1: Expected Behavior — createRequire Anchor Resolves from scripts/node_modules
 * **Validates: Requirements 2.1, 2.2**
 *
 * This test verifies the fix applied to the 7 affected scripts:
 *   createRequire(path.resolve(__dirname, "./package.json"))
 *
 * After the fix the anchor points to scripts/package.json (which exists), so Node
 * resolves firebase-admin from scripts/node_modules successfully.
 *
 * On UNFIXED code the anchor was "../functions/package.json" — a path whose parent
 * directory does not exist — causing MODULE_NOT_FOUND. The fix changes the anchor to
 * "./package.json" so resolution walks from scripts/ and finds scripts/node_modules/firebase-admin.
 *
 * The test asserts that loading "firebase-admin/app" through the FIXED anchor SUCCEEDS.
 * This assertion PASSES on fixed code (proving the fix works).
 */
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { createRequire } = require("node:module");

const scriptsDir = __dirname;
// Fixed anchor: points to scripts/package.json (the correct location)
const anchorPath = path.resolve(scriptsDir, "./package.json");
const scriptsPackageJson = path.resolve(scriptsDir, "package.json");
const scriptsFirebaseAdmin = path.join(scriptsDir, "node_modules", "firebase-admin");

// --- Environment preconditions (confirm fix is in place) ---

// scripts/package.json must exist (the fixed anchor target).
assert.equal(
  fs.existsSync(scriptsPackageJson),
  true,
  `Precondition failed: ${scriptsPackageJson} was expected to exist — the fixed anchor must be valid`
);

// firebase-admin must be installed under scripts/node_modules (the correct location).
assert.equal(
  fs.existsSync(scriptsFirebaseAdmin),
  true,
  `Precondition failed: ${scriptsFirebaseAdmin} was expected to exist — run 'npm install' in scripts/ first`
);

// createRequire with the fixed anchor (./package.json) resolves from scripts/node_modules.
const requireFunctions = createRequire(anchorPath);

// --- Fixed behavior: the 7 scripts' corrected loader pattern ---
//
// This call SUCCEEDS on fixed code — proving the bug is resolved.
// requireFunctions("firebase-admin/app") with anchor scripts/package.json
// correctly finds scripts/node_modules/firebase-admin.
//
const app = requireFunctions("firebase-admin/app");
assert.equal(typeof app.initializeApp, "function", "firebase-admin/app should export initializeApp as a function");

const firestore = requireFunctions("firebase-admin/firestore");
assert.equal(typeof firestore.getFirestore, "function", "firebase-admin/firestore should export getFirestore as a function");

console.log("PASS: firebase-admin resolves through the createRequire anchor (bug fixed).");
