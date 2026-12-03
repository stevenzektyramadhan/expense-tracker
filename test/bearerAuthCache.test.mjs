import test from "node:test";
import assert from "node:assert/strict";
import {
  createBearerAuthResolver,
  readJwtExpiryMs,
} from "../src/lib/bearerAuthCache.mjs";

const makeJwtWithExp = (expSeconds) => {
  const header = Buffer.from(JSON.stringify({ alg: "HS256", typ: "JWT" })).toString("base64url");
  const payload = Buffer.from(JSON.stringify({ sub: "user-1", exp: expSeconds })).toString("base64url");
  return `${header}.${payload}.signature`;
};

test("Given concurrent calls with the same bearer token, When resolving, Then verifyFn runs only once and caches within TTL", async () => {
  let now = 1_000_000;
  let verifyCalls = 0;
  const token = makeJwtWithExp(Math.floor((now + 120_000) / 1000));

  const resolve = createBearerAuthResolver({
    ttlMs: 30_000,
    nowFn: () => now,
    verifyFn: async () => {
      verifyCalls += 1;
      await new Promise((r) => setTimeout(r, 10));
      return { id: "user-1" };
    },
  });

  const [u1, u2, u3] = await Promise.all([
    resolve(token),
    resolve(token),
    resolve(token),
  ]);

  assert.equal(verifyCalls, 1);
  assert.deepEqual(u1, { id: "user-1" });
  assert.deepEqual(u2, { id: "user-1" });
  assert.deepEqual(u3, { id: "user-1" });

  // Cached hit within TTL
  now += 15_000;
  const u4 = await resolve(token);
  assert.equal(verifyCalls, 1);
  assert.deepEqual(u4, { id: "user-1" });

  // Expired after TTL
  now += 20_000;
  const u5 = await resolve(token);
  assert.equal(verifyCalls, 2);
  assert.deepEqual(u5, { id: "user-1" });
});

test("Given a JWT expiring sooner than TTL, When caching, Then cache expires before JWT exp", async () => {
  let now = 1_000_000;
  let verifyCalls = 0;
  const token = makeJwtWithExp(Math.floor((now + 5_000) / 1000));

  const resolve = createBearerAuthResolver({
    ttlMs: 30_000,
    nowFn: () => now,
    verifyFn: async () => {
      verifyCalls += 1;
      return { id: "user-short" };
    },
  });

  assert.equal(readJwtExpiryMs(token), Math.floor((now + 5_000) / 1000) * 1000);
  await resolve(token);
  assert.equal(verifyCalls, 1);

  now += 2_000;
  await resolve(token);
  assert.equal(verifyCalls, 1);

  // Past jwtExpMs - 1000ms safety margin
  now += 3_000;
  await resolve(token);
  assert.equal(verifyCalls, 2);
});

test("Given verifyFn returns null, When resolving, Then failed lookups are not cached", async () => {
  let verifyCalls = 0;
  const token = "invalid.token.value";

  const resolve = createBearerAuthResolver({
    ttlMs: 30_000,
    verifyFn: async () => {
      verifyCalls += 1;
      return null;
    },
  });

  assert.equal(await resolve(token), null);
  assert.equal(await resolve(token), null);
  assert.equal(verifyCalls, 2);
});
