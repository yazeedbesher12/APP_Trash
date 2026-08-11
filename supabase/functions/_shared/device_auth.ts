import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { ApiError, withTimeout } from "./http.ts";

export interface AuthenticatedDevice {
  id: string;
  deviceCode: string;
}

export function asAdminClient(client: unknown): SupabaseClient {
  return client as SupabaseClient;
}

function bytesToHex(bytes: Uint8Array): string {
  return Array.from(bytes).map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return bytesToHex(new Uint8Array(digest));
}

export function constantTimeEqual(left: string, right: string): boolean {
  const maximum = Math.max(left.length, right.length);
  let difference = left.length ^ right.length;
  for (let index = 0; index < maximum; index += 1) {
    difference |= (left.charCodeAt(index) || 0) ^
      (right.charCodeAt(index) || 0);
  }
  return difference === 0;
}

export async function authenticateDevice(
  request: Request,
  admin: SupabaseClient,
  endpoint: string,
): Promise<AuthenticatedDevice> {
  const deviceCode = request.headers.get("x-device-code")?.trim() ?? "";
  const token = request.headers.get("x-device-token") ?? "";
  if (
    !/^[A-Z0-9][A-Z0-9_-]{2,63}$/.test(deviceCode) || token.length < 32 ||
    token.length > 512
  ) {
    throw new ApiError(
      401,
      "invalid_device_credentials",
      "Device authentication failed",
    );
  }

  const { data: device, error: deviceError } = await withTimeout(
    admin.from("devices").select("id, device_code").eq(
      "device_code",
      deviceCode,
    ).eq("is_active", true).maybeSingle(),
  );
  if (deviceError || !device) {
    throw new ApiError(
      401,
      "invalid_device_credentials",
      "Device authentication failed",
    );
  }

  const { data: credential, error: credentialError } = await withTimeout(
    admin.from("device_credentials").select("token_sha256").eq(
      "device_id",
      device.id,
    ).eq("is_active", true).is("revoked_at", null).maybeSingle(),
  );
  const presentedHash = await sha256Hex(token);
  if (
    credentialError || !credential ||
    !constantTimeEqual(presentedHash, credential.token_sha256)
  ) {
    throw new ApiError(
      401,
      "invalid_device_credentials",
      "Device authentication failed",
    );
  }

  const since = new Date(Date.now() - 60_000).toISOString();
  const { count, error: countError } = await withTimeout(
    admin.from("device_api_requests").select("id", {
      count: "exact",
      head: true,
    }).eq("device_id", device.id).gte("requested_at", since),
  );
  if (countError) {
    throw new ApiError(
      503,
      "rate_limit_unavailable",
      "Device service is temporarily unavailable",
    );
  }
  if ((count ?? 0) >= 120) {
    throw new ApiError(429, "rate_limited", "Too many device requests");
  }

  const { error: requestError } = await withTimeout(
    admin.from("device_api_requests").insert({
      device_id: device.id,
      endpoint,
    }),
  );
  if (requestError) {
    throw new ApiError(
      503,
      "rate_limit_unavailable",
      "Device service is temporarily unavailable",
    );
  }

  if (crypto.getRandomValues(new Uint8Array(1))[0] < 3) {
    await admin.from("device_api_requests").delete().lt(
      "requested_at",
      new Date(Date.now() - 86_400_000).toISOString(),
    );
  }
  return { id: device.id, deviceCode: device.device_code };
}
