import { isRecentAuth, readLastAuthTime } from "./recent_auth.ts";

function tokenWith(payload: unknown): string {
  const encoded = btoa(JSON.stringify(payload))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `header.${encoded}.signature`;
}

function expectEqual(actual: unknown, expected: unknown) {
  if (actual !== expected) {
    throw new Error(`Expected ${expected}, received ${actual}`);
  }
}

Deno.test("reads the latest sign-in from the amr claim", () => {
  const token = tokenWith({
    iat: 9000,
    amr: [
      { method: "totp", timestamp: 2000 },
      { method: "password", timestamp: 1000 },
    ],
  });
  expectEqual(readLastAuthTime(token), 2000);
});

Deno.test("a refreshed token does not count as a new sign-in", () => {
  const token = tokenWith({
    iat: 9000,
    amr: [
      { method: "token_refresh", timestamp: 9000 },
      { method: "password", timestamp: 1000 },
    ],
  });
  expectEqual(readLastAuthTime(token), 1000);
});

Deno.test("rejects tokens without a usable sign-in time", () => {
  expectEqual(readLastAuthTime(tokenWith({ iat: 9000 })), null);
  expectEqual(readLastAuthTime(tokenWith({ amr: ["pwd"] })), null);
  expectEqual(readLastAuthTime(tokenWith(null)), null);
  expectEqual(readLastAuthTime("not-a-jwt"), null);
});

Deno.test("accepts only sign-ins from the last five minutes", () => {
  expectEqual(isRecentAuth(1000, 1000), true);
  expectEqual(isRecentAuth(1000, 1300), true);
  expectEqual(isRecentAuth(1000, 1301), false);
  expectEqual(isRecentAuth(1030, 1000), true);
  expectEqual(isRecentAuth(2000, 1000), false);
  expectEqual(isRecentAuth(null, 1000), false);
});
