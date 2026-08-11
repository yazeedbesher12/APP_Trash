import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { ApiError } from "./http.ts";
import { canonicalBins, exactKeys, requiredWasteType } from "./validation.ts";
import { constantTimeEqual, sha256Hex } from "./device_auth.ts";

Deno.test("canonical waste mapping contains exactly four categories", () => {
  assertEquals(canonicalBins, { metal: 1, plastic: 2, paper: 3, other: 4 });
});

Deno.test("glass is rejected as a waste category", () => {
  assertThrows(() => requiredWasteType({ waste_type: "glass" }), ApiError);
});

Deno.test("unexpected payload fields are rejected", () => {
  assertThrows(
    () => exactKeys({ state: "online", secret: "no" }, ["state"]),
    ApiError,
  );
});

Deno.test("hash comparison is constant-work and exact", async () => {
  const digest = await sha256Hex("a-device-token-with-at-least-32-chars");
  assertEquals(digest.length, 64);
  assertEquals(constantTimeEqual(digest, digest), true);
  assertEquals(constantTimeEqual(digest, `${digest.substring(0, 63)}0`), false);
});
