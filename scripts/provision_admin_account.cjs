/* Provision the explicitly allowlisted administrator without storing credentials
 * in source control. Requires GOOGLE_APPLICATION_CREDENTIALS and
 * ADMIN_TEMPORARY_PASSWORD in the process environment.
 */
const crypto = require('node:crypto');
const admin = require('firebase-admin');

const email = 'deoris.noreply@gmail.com';
const temporaryPassword = process.env.ADMIN_TEMPORARY_PASSWORD;
if (!temporaryPassword || temporaryPassword.length < 8) {
  throw new Error('Set ADMIN_TEMPORARY_PASSWORD to the temporary password (at least 8 characters).');
}
if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) {
  throw new Error('Set GOOGLE_APPLICATION_CREDENTIALS to a Firebase service-account JSON file.');
}

admin.initializeApp();
const auth = admin.auth();
const db = admin.firestore();

async function main() {
  let user;
  try {
    user = await auth.getUserByEmail(email);
    throw new Error(`An account already exists for ${email} (uid ${user.uid}); refusing to overwrite it.`);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
  }

  user = await auth.createUser({
    email,
    password: temporaryPassword,
    emailVerified: true,
    displayName: 'Administrator',
  });
  const digest = crypto.createHash('sha256').update(user.uid).digest();
  const numericId = digest.readUInt32BE(0) & 0x7fffffff;
  await db.collection('users').doc(user.uid).set({
    numericId,
    name: 'Administrator',
    email,
    role: 'admin',
    ownedStoreIds: [],
    memberStoreIds: [],
    storeGrants: [],
    mustChangePassword: true,
    mustChangePasswordSince: admin.firestore.FieldValue.serverTimestamp(),
  });
  console.log(JSON.stringify({ email, uid: user.uid, mustChangePassword: true }));
}

main().catch((error) => {
  console.error(error.message || error);
  process.exitCode = 1;
});
