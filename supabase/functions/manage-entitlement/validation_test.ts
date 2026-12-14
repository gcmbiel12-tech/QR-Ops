import {
  isValidIsoDate,
  isValidProviderReference,
  isValidUserId,
} from "./validation.ts";

Deno.test("accepts ISO timestamps with timezone", () => {
  if (!isValidIsoDate("2026-12-13T14:30:00.000Z")) {
    throw new Error("Expected UTC timestamp to be valid");
  }
  if (!isValidIsoDate("2026-12-13T11:30:00-03:00")) {
    throw new Error("Expected offset timestamp to be valid");
  }
});

Deno.test("rejects ambiguous and impossible dates", () => {
  for (
    const value of [
      "2026-12-13",
      "13/12/2026",
      "2026-02-30T10:00:00Z",
      "2026-12-13T25:00:00Z",
      "not-a-date",
    ]
  ) {
    if (isValidIsoDate(value)) {
      throw new Error(`Unexpected valid date: ${value}`);
    }
  }
});

Deno.test("validates user UUID format", () => {
  if (!isValidUserId("550e8400-e29b-41d4-a716-446655440000")) {
    throw new Error("Expected UUID to be valid");
  }
  if (isValidUserId("not-a-uuid")) {
    throw new Error("Expected malformed UUID to be rejected");
  }
});

Deno.test("limits provider references without rejecting null", () => {
  if (!isValidProviderReference(null)) {
    throw new Error("Expected null reference to be valid");
  }
  if (!isValidProviderReference("ref-123")) {
    throw new Error("Expected short reference to be valid");
  }
  if (isValidProviderReference("x".repeat(201))) {
    throw new Error("Expected oversized reference to be rejected");
  }
});
