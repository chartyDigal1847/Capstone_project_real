const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");

const projectId = process.env.GCLOUD_PROJECT || "demo-localspot";
const authHost = "http://127.0.0.1:9099";
const workerBase = process.env.WORKER_BASE_URL || "http://127.0.0.1:8788";

async function request(url, options = {}) {
  const response = await fetch(url, options);
  const body = await response.json().catch(() => null);
  return { response, body };
}

async function main() {
  const email = `profile-${randomUUID()}@example.test`;
  const signup = await request(`${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ email, password: "Locentra123!", returnSecureToken: true }),
  });
  assert.equal(signup.response.status, 200, `Auth signup failed: ${JSON.stringify(signup.body)}`);

  const bootstrap = await request(`${workerBase}/api/v1/auth/profile/bootstrap`, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-firebase-appcheck": "Bearer local-emulator-test",
      authorization: `Bearer ${signup.body.idToken}`,
    },
    body: JSON.stringify({}),
  });
  assert.equal(bootstrap.response.status, 200, `Profile bootstrap failed: ${JSON.stringify(bootstrap.body)}`);
  assert.equal(bootstrap.body?.ok, true, `Bootstrap response not ok: ${JSON.stringify(bootstrap.body)}`);

  // On first creation the response has { created: true, role: "customer" }.
  // On idempotent retry it has { created: false, profile: { role: { stringValue } } }.
  const role = bootstrap.body.created
    ? bootstrap.body.role
    : bootstrap.body.profile?.role?.stringValue;
  assert.equal(role, "customer", `Expected customer role, got: ${JSON.stringify(bootstrap.body)}`);
  console.log("Auth profile bootstrap smoke check passed");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});