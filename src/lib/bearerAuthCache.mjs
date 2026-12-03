import crypto from "node:crypto";

/**
 * Extracts the JWT `exp` claim in milliseconds as an upper cache bound.
 * Never used for authentication; only prevents caching past token expiry.
 */
export function readJwtExpiryMs(token) {
  if (typeof token !== "string") return null;
  const parts = token.split(".");
  if (parts.length !== 3 || !parts[1]) return null;

  try {
    const payload = JSON.parse(Buffer.from(parts[1], "base64url").toString("utf8"));
    return typeof payload?.exp === "number" && Number.isFinite(payload.exp)
      ? payload.exp * 1000
      : null;
  } catch {
    return null;
  }
}

/**
 * Creates a bounded TTL + in-flight deduplication resolver for bearer token lookups.
 */
export function createBearerAuthResolver({
  verifyFn,
  ttlMs = 30_000,
  maxEntries = 200,
  nowFn = () => Date.now(),
}) {
  const cache = new Map();
  const inFlight = new Map();

  const hashToken = (token) =>
    crypto.createHash("sha256").update(token).digest("hex");

  return async function resolveBearerUser(token) {
    if (!token || typeof token !== "string") return null;

    const now = nowFn();
    const tokenKey = hashToken(token);
    const cached = cache.get(tokenKey);
    if (cached) {
      if (cached.expiresAt > now) {
        return cached.user;
      }
      cache.delete(tokenKey);
    }

    const pending = inFlight.get(tokenKey);
    if (pending) {
      return pending;
    }

    const lookupPromise = (async () => {
      try {
        const user = await verifyFn(token);
        if (!user) return null;

        const completedAt = nowFn();
        const jwtExpMs = readJwtExpiryMs(token);
        const expiresAt =
          jwtExpMs !== null
            ? Math.min(completedAt + ttlMs, jwtExpMs - 1_000)
            : completedAt + ttlMs;

        if (expiresAt > completedAt) {
          if (cache.size >= maxEntries) {
            const oldestKey = cache.keys().next().value;
            if (oldestKey !== undefined) {
              cache.delete(oldestKey);
            }
          }
          cache.set(tokenKey, { user, expiresAt });
        }

        return user;
      } catch {
        return null;
      } finally {
        inFlight.delete(tokenKey);
      }
    })();

    inFlight.set(tokenKey, lookupPromise);
    return lookupPromise;
  };
}
