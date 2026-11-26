const assert = require("node:assert/strict");
const path = require("node:path");
const { createRequire } = require("node:module");
const requireFunctions = createRequire(path.resolve(__dirname, "./package.json"));
const { initializeApp } = requireFunctions("firebase-admin/app");
const { getFirestore } = requireFunctions("firebase-admin/firestore");

const projectId = process.env.GCLOUD_PROJECT || "demo-localspot";
const authHost = "http://127.0.0.1:9099";
const workerBase = process.env.WORKER_BASE_URL || "http://127.0.0.1:8788";
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST || "127.0.0.1:8080";
process.env.FIRESTORE_EMULATOR_HOST = firestoreHost;
const adminApp = initializeApp({ projectId }, "callable-authorization-smoke");
const db = getFirestore(adminApp);

async function jsonRequest(url, options = {}) {
  const response = await fetch(url, options);
  const text = await response.text();
  let body;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    body = text;
  }
  return { response, body };
}

async function createUser() {
  const email = `callable-${Date.now()}-${Math.random().toString(16).slice(2)}@example.test`;
  const result = await jsonRequest(`${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ email, password: "Locentra123!", returnSecureToken: true }),
  });
  assert.equal(result.response.status, 200, `Auth signup failed: ${JSON.stringify(result.body)}`);
  return result.body;
}

async function workerApi(token, endpoint, data, method = "POST") {
  const headers = {
    "content-type": "application/json",
    "x-firebase-appcheck": "Bearer local-emulator-test",
  };
  if (token) headers.authorization = `Bearer ${token}`;
  return jsonRequest(`${workerBase}${endpoint}`, {
    method,
    headers,
    body: JSON.stringify(data),
  });
}

async function bootstrapProfile(user) {
  const result = await workerApi(user.idToken, "/api/v1/auth/profile/bootstrap", {});
  assert.equal(result.response.status, 200, `Profile bootstrap failed: ${JSON.stringify(result.body)}`);
  for (let attempt = 0; attempt < 30; attempt++) {
    const profile = await db.collection("users").doc(user.localId).get();
    if (profile.exists) return profile;
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  throw new Error(`Worker profile bootstrap did not create profile for ${user.localId}`);
}

async function deleteWhere(collection, field, value) {
  const matches = await db.collection(collection).where(field, "==", value).get();
  if (matches.empty) return;
  const batch = db.batch();
  for (const doc of matches.docs) batch.delete(doc.ref);
  await batch.commit();
}

async function cleanup(users, storeId, tourId, listingId, productId) {
  if (listingId != null) {
    await deleteWhere("stockMovements", "listingId", listingId);
    await deleteWhere("listings", "numericId", listingId);
  }
  if (productId != null) await deleteWhere("products", "numericId", productId);
  if (tourId != null) await deleteWhere("tours", "numericId", tourId);
  if (storeId != null) {
    await deleteWhere("auditLogs", "storeId", storeId);
    await deleteWhere("stores", "numericId", storeId);
  }
  for (const user of users) {
    if (!user) continue;
    await deleteWhere("feedback", "uid", user.localId);
    await deleteWhere("reports", "uid", user.localId);
    await deleteWhere("systemRateLimits", "uid", user.localId);
    await db.collection("users").doc(user.localId).delete().catch(() => {});
    await db.collection("systemRateLimits").doc(`${user.localId}_storeApplication`).delete().catch(() => {});
    await jsonRequest(`${authHost}/identitytoolkit.googleapis.com/v1/accounts:delete?key=fake-api-key`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ idToken: user.idToken }),
    }).catch(() => {});
  }
}

async function main() {
  let owner;
  let other;
  let storeId;
  let tourId;
  let listingId;
  let productId;
  try {
    owner = await createUser();
    await bootstrapProfile(owner);

    // Feedback submission and rate limiting
    const feedback = await workerApi(owner.idToken, "/api/v1/feedback", {
      topic: "Search",
      body: "The result list loaded slowly.",
    });
    assert.equal(feedback.response.status, 200, `Feedback submission failed: ${JSON.stringify(feedback.body)}`);
    assert.ok(Number.isSafeInteger(feedback.body?.id), `Missing feedback id: ${JSON.stringify(feedback.body)}`);

    const badFeedback = await workerApi(owner.idToken, "/api/v1/feedback", {
      topic: " ",
      body: "Invalid empty topic",
    });
    assert.equal(badFeedback.response.status, 400, `Expected 400 for blank topic; got ${JSON.stringify(badFeedback.body)}`);

    for (let index = 1; index < 5; index++) {
      const accepted = await workerApi(owner.idToken, "/api/v1/feedback", {
        topic: `Topic ${index}`,
        body: "Rate limit coverage",
      });
      assert.equal(accepted.response.status, 200, `Feedback request ${index} failed: ${JSON.stringify(accepted.body)}`);
    }
    const throttled = await workerApi(owner.idToken, "/api/v1/feedback", {
      topic: "Too many",
      body: "This request must be throttled",
    });
    assert.equal(throttled.response.status, 429, `Expected 429 for rate-limited feedback; got ${JSON.stringify(throttled.body)}`);

    // Report submission
    const report = await workerApi(owner.idToken, "/api/v1/reports", {
      target: "listing",
      reason: "The price may be out of date.",
    });
    assert.equal(report.response.status, 200, `Report submission failed: ${JSON.stringify(report.body)}`);
    assert.ok(Number.isSafeInteger(report.body?.id), `Missing report id: ${JSON.stringify(report.body)}`);

    // Store application
    const submission = await workerApi(owner.idToken, "/api/v1/stores/applications", {
      name: "Callable smoke store",
      type: "hardware",
      lat: 14.6195,
      lng: 121.0568,
      barangay: "Project 4",
      city: "Quezon City",
      address: "Test address",
      landmark: "Test landmark",
      schedule: "Daily",
      is_mobile: false,
      verification_note: "",
    });
    assert.equal(submission.response.status, 200, `Store submission failed: ${JSON.stringify(submission.body)}`);
    storeId = submission.body?.id;
    assert.ok(Number.isSafeInteger(storeId), `Missing store ID: ${JSON.stringify(submission.body)}`);

    // Non-admin cannot approve a store
    const approveAttempt = await workerApi(owner.idToken, "/api/v1/admin/stores/review", { storeId, status: "approved" });
    assert.equal(approveAttempt.response.status, 403, `Expected 403 for non-admin store approval; got ${JSON.stringify(approveAttempt.body)}`);

    // Approve via admin SDK for subsequent tests
    const storeQuery = await db.collection("stores").where("numericId", "==", storeId).limit(1).get();
    assert.equal(storeQuery.size, 1, "Store document not found after submission");
    await storeQuery.docs[0].ref.update({ status: "approved" });

    // Tour management
    const tour = await workerApi(owner.idToken, "/api/v1/tours/manage", {
      action: "create",
      storeId,
      title: "Callable smoke tour",
    });
    assert.equal(tour.response.status, 200, `Owner tour creation failed: ${JSON.stringify(tour.body)}`);
    tourId = tour.body?.id;
    assert.ok(Number.isSafeInteger(tourId), `Missing tour ID: ${JSON.stringify(tour.body)}`);

    // Listing creation
    const listing = await workerApi(owner.idToken, "/api/v1/listings", {
      storeId,
      name: "Smoke hammer",
      category: "Hardware",
      price: 150,
      unit: "piece",
      quantity: 3,
      availability: "in_stock",
    });
    assert.equal(listing.response.status, 200, `Owner listing create failed: ${JSON.stringify(listing.body)}`);
    listingId = listing.body?.id;
    productId = listing.body?.productId;
    assert.ok(Number.isSafeInteger(listingId), `Missing listing ID: ${JSON.stringify(listing.body)}`);

    // Other user cannot edit tour or listing
    other = await createUser();
    await bootstrapProfile(other);

    const tourConnectAttempt = await workerApi(other.idToken, "/api/v1/tours/manage", {
      action: "connect",
      tourId,
      fromNodeId: 1,
      toNodeId: 2,
    });
    assert.equal(tourConnectAttempt.response.status, 403, `Expected 403 for non-owner tour edit; got ${JSON.stringify(tourConnectAttempt.body)}`);

    const listingUpdateAttempt = await workerApi(other.idToken, "/api/v1/listings/update", { listingId, price: 1 });
    assert.equal(listingUpdateAttempt.response.status, 403, `Expected 403 for non-owner listing update; got ${JSON.stringify(listingUpdateAttempt.body)}`);

    console.log("Callable authorization smoke checks passed (customer cannot approve or edit another store listing; owner can create a listing)");
  } finally {
    await cleanup([owner, other], storeId, tourId, listingId, productId);
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
}).finally(() => db.terminate());