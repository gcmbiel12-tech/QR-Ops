const MAX_AUTH_AGE_SECONDS = 5 * 60;
const CLOCK_SKEW_SECONDS = 60;

/**
 * Returns when the user last authenticated, in Unix seconds.
 *
 * Supabase Auth does not issue the OIDC `auth_time` claim. It records each
 * authentication in `amr`, and keeps those timestamps when a token is
 * refreshed. `iat` must not be used: it changes on every refresh.
 */
export function readLastAuthTime(token: string): number | null {
  const payloadPart = token.split(".")[1];
  if (!payloadPart) return null;
  try {
    const base64 = payloadPart.replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, "=");
    const payload = JSON.parse(atob(padded)) as { amr?: unknown } | null;
    if (!Array.isArray(payload?.amr)) return null;

    let latest: number | null = null;
    for (const entry of payload.amr) {
      if (entry === null || typeof entry !== "object") continue;
      const { method, timestamp } = entry as {
        method?: unknown;
        timestamp?: unknown;
      };
      if (method === "token_refresh") continue;
      if (typeof timestamp !== "number" || !Number.isFinite(timestamp)) {
        continue;
      }
      if (latest === null || timestamp > latest) latest = timestamp;
    }
    return latest;
  } catch {
    return null;
  }
}

export function isRecentAuth(
  authTime: number | null,
  nowSeconds: number = Date.now() / 1000,
): boolean {
  if (authTime === null) return false;
  const age = nowSeconds - authTime;
  return age >= -CLOCK_SKEW_SECONDS && age <= MAX_AUTH_AGE_SECONDS;
}
