import { ApiError } from "./http.ts";

export const canonicalBins = {
  metal: 1,
  plastic: 2,
  paper: 3,
  other: 4,
} as const;

export type WasteType = keyof typeof canonicalBins;

export function exactKeys(
  payload: Record<string, unknown>,
  required: readonly string[],
  optional: readonly string[] = [],
): void {
  const allowed = new Set([...required, ...optional]);
  if (
    required.some((key) => !(key in payload)) ||
    Object.keys(payload).some((key) => !allowed.has(key))
  ) {
    throw new ApiError(400, "invalid_payload", "Payload fields are invalid");
  }
}

export function requiredString(
  payload: Record<string, unknown>,
  key: string,
  minimum = 1,
  maximum = 128,
): string {
  const value = payload[key];
  if (
    typeof value !== "string" || value.length < minimum ||
    value.length > maximum
  ) {
    throw new ApiError(400, "invalid_payload", `${key} is invalid`);
  }
  return value;
}

export function optionalString(
  payload: Record<string, unknown>,
  key: string,
  maximum: number,
): string | null {
  const value = payload[key];
  if (value === undefined || value === null) return null;
  if (typeof value !== "string" || value.length > maximum) {
    throw new ApiError(400, "invalid_payload", `${key} is invalid`);
  }
  return value;
}

export function requiredNumber(
  payload: Record<string, unknown>,
  key: string,
  minimum: number,
  maximum: number,
): number {
  const value = payload[key];
  if (
    typeof value !== "number" || !Number.isFinite(value) || value < minimum ||
    value > maximum
  ) {
    throw new ApiError(400, "invalid_payload", `${key} is invalid`);
  }
  return value;
}

export function requiredInteger(
  payload: Record<string, unknown>,
  key: string,
  minimum: number,
  maximum: number,
): number {
  const value = requiredNumber(payload, key, minimum, maximum);
  if (!Number.isInteger(value)) {
    throw new ApiError(400, "invalid_payload", `${key} must be an integer`);
  }
  return value;
}

export function requiredBoolean(
  payload: Record<string, unknown>,
  key: string,
): boolean {
  if (typeof payload[key] !== "boolean") {
    throw new ApiError(400, "invalid_payload", `${key} is invalid`);
  }
  return payload[key] as boolean;
}

export function requiredEnum<T extends string>(
  payload: Record<string, unknown>,
  key: string,
  allowed: readonly T[],
): T {
  const value = payload[key];
  if (typeof value !== "string" || !allowed.includes(value as T)) {
    throw new ApiError(400, "invalid_payload", `${key} is invalid`);
  }
  return value as T;
}

export function requiredTimestamp(
  payload: Record<string, unknown>,
  key: string,
): string {
  const value = requiredString(payload, key, 20, 40);
  const parsed = Date.parse(value);
  if (!Number.isFinite(parsed)) {
    throw new ApiError(
      400,
      "invalid_payload",
      `${key} is not an ISO timestamp`,
    );
  }
  const maximumClockSkewMs = 10 * 60 * 1000;
  if (parsed > Date.now() + maximumClockSkewMs) {
    throw new ApiError(
      400,
      "invalid_payload",
      `${key} is too far in the future`,
    );
  }
  return new Date(parsed).toISOString();
}

export function requiredIdempotencyKey(
  payload: Record<string, unknown>,
): string {
  const value = requiredString(payload, "idempotency_key", 8, 128);
  if (!/^[A-Za-z0-9._:-]+$/.test(value)) {
    throw new ApiError(
      400,
      "invalid_payload",
      "idempotency_key has invalid characters",
    );
  }
  return value;
}

export function requiredUuid(
  payload: Record<string, unknown>,
  key: string,
): string {
  const value = requiredString(payload, key, 36, 36);
  if (
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(value)
  ) {
    throw new ApiError(400, "invalid_payload", `${key} is invalid`);
  }
  return value;
}

export function requiredWasteType(payload: Record<string, unknown>): WasteType {
  return requiredEnum(
    payload,
    "waste_type",
    Object.keys(canonicalBins) as WasteType[],
  );
}

export function jsonObject(
  payload: Record<string, unknown>,
  key: string,
  maximumBytes = 4096,
): Record<string, unknown> {
  const value = payload[key];
  if (value === undefined || value === null) return {};
  if (Array.isArray(value) || typeof value !== "object") {
    throw new ApiError(400, "invalid_payload", `${key} must be an object`);
  }
  if (
    new TextEncoder().encode(JSON.stringify(value)).byteLength > maximumBytes
  ) {
    throw new ApiError(400, "invalid_payload", `${key} is too large`);
  }
  return value as Record<string, unknown>;
}
