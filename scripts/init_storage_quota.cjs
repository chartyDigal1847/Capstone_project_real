/**
 * Bootstraps system_config/storage_quota in Firestore using the Firebase Admin SDK.
 * Run with: GOOGLE_APPLICATION_CREDENTIALS=path/to/key.json node init_storage_quota.cjs
 * Or if the project uses ADC: node init_storage_quota.cjs
 */
'use strict';
const admin = require('firebase-admin');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const PROJECT_ID = 'locentra-spark-trial-20261117';
const LIMIT = 9_000_000_000;

async function main() {
  admin.initializeApp({ projectId: PROJECT_ID });
  const db = getFirestore();
  const ref = db.collection('system_config').doc('storage_quota');
  const snap = await ref.get();
  const existing = snap.exists ? snap.data() : null;

  if (existing?.uploadEnabled === true && existing?.maintenanceLock !== true) {
    console.log('system_config/storage_quota already has uploadEnabled=true — nothing to do.');
    return;
  }

  await ref.set({
    storageProvider: 'cloudflare_r2',
    limitBytes: LIMIT,
    usedBytes: existing?.usedBytes ?? 0,
    reservedBytes: 0,
    remainingBytes: LIMIT - (existing?.usedBytes ?? 0),
    usagePercent: ((existing?.usedBytes ?? 0) / LIMIT) * 100,
    uploadEnabled: true,
    maintenanceLock: false,
    reconciliationState: 'not-reconciled',
    updatedAt: FieldValue.serverTimestamp(),
  }, { merge: true });

  console.log('✓ system_config/storage_quota initialized — uploadEnabled=true');
  console.log('  Run a storage reconciliation from the admin panel to verify actual usage.');
}

main().catch((err) => {
  console.error('Failed:', err.message || err);
  process.exitCode = 1;
});
