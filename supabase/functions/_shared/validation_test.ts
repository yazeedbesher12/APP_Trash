import { assertEquals, assertRejects, assertThrows } from "jsr:@std/assert@1";
import { ApiError } from "./http.ts";
import {
  canonicalBins,
  exactKeys,
  requiredUuid,
  requiredWasteType,
} from "./validation.ts";
import {
  constantTimeEqual,
  readDeviceAuthSecrets,
  sha256Hex,
  validateDeviceCredentialHeaders,
  wisbinDeviceCode,
} from "./device_auth.ts";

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

Deno.test("administrator bin requests require valid UUIDs", () => {
  assertEquals(
    requiredUuid({ bin_id: "90000000-0000-4000-8000-000000000001" }, "bin_id"),
    "90000000-0000-4000-8000-000000000001",
  );
  assertThrows(
    () => requiredUuid({ bin_id: "not-a-uuid" }, "bin_id"),
    ApiError,
  );
});

Deno.test("hash comparison is constant-work and exact", async () => {
  const digest = await sha256Hex("a-device-token-with-at-least-32-chars");
  assertEquals(digest.length, 64);
  assertEquals(constantTimeEqual(digest, digest), true);
  assertEquals(constantTimeEqual(digest, `${digest.substring(0, 63)}0`), false);
});

Deno.test("single-device secrets accept only the configured token", async () => {
  const token = "a-new-device-token-with-at-least-32-characters";
  const secrets = {
    deviceCode: wisbinDeviceCode,
    tokenHash: await sha256Hex(token),
  };
  const valid = new Request("https://example.test", {
    headers: {
      "x-device-code": wisbinDeviceCode,
      "x-device-token": token,
    },
  });
  assertEquals(
    await validateDeviceCredentialHeaders(valid, secrets),
    wisbinDeviceCode,
  );

  const invalid = new Request("https://example.test", {
    headers: {
      "x-device-code": wisbinDeviceCode,
      "x-device-token": `${token}-invalid`,
    },
  });
  await assertRejects(
    () => validateDeviceCredentialHeaders(invalid, secrets),
    ApiError,
    "Device authentication failed",
  );
});

Deno.test("device auth secrets require the fixed device and SHA-256 hash", () => {
  const digest = "a".repeat(64);
  assertEquals(
    readDeviceAuthSecrets((name) =>
      name === "WISBIN_DEVICE_CODE" ? wisbinDeviceCode : digest
    ),
    { deviceCode: wisbinDeviceCode, tokenHash: digest },
  );
  assertThrows(
    () => readDeviceAuthSecrets(() => undefined),
    ApiError,
    "Device authentication is unavailable",
  );
  assertThrows(
    () =>
      readDeviceAuthSecrets((name) =>
        name === "WISBIN_DEVICE_CODE" ? "ANOTHER_DEVICE" : digest
      ),
    ApiError,
    "Device authentication is unavailable",
  );
});
