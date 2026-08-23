import "@supabase/functions-js/edge-runtime.d.ts";
import { constantTimeEqual } from "../_shared/device_auth.ts";
import {
  ApiError,
  handleError,
  jsonResponse,
  parseJsonObject,
} from "../_shared/http.ts";
import {
  exactKeys,
  requiredEnum,
  requiredNumber,
  requiredString,
  requiredUuid,
} from "../_shared/validation.ts";
import {
  type AlertDelivery,
  readFirebaseServiceAccount,
  sendFirebaseAlert,
} from "./fcm.ts";

function optionalBinNumber(payload: Record<string, unknown>): number | null {
  if (payload.bin_number === null) return null;
  const value = requiredNumber(payload, "bin_number", 1, 4);
  if (!Number.isInteger(value)) {
    throw new ApiError(400, "invalid_payload", "bin_number is invalid");
  }
  return value;
}

function optionalFillPercent(payload: Record<string, unknown>): number | null {
  if (payload.fill_percent === null) return null;
  return Math.round(requiredNumber(payload, "fill_percent", 0, 100));
}

export default {
  fetch: async (request: Request): Promise<Response> => {
    try {
      const configuredSecret = Deno.env.get("ALERT_WEBHOOK_SECRET")?.trim() ??
        "";
      const presentedSecret = request.headers.get("x-wisbin-webhook-secret") ??
        "";
      if (
        configuredSecret.length < 64 ||
        !constantTimeEqual(presentedSecret, configuredSecret)
      ) {
        throw new ApiError(401, "unauthorized", "Authentication failed");
      }

      const payload = await parseJsonObject(request, 16_384);
      exactKeys(payload, [
        "delivery_id",
        "alert_id",
        "alert_type",
        "severity",
        "message_key",
        "bin_number",
        "fill_percent",
      ]);
      const alert: AlertDelivery = {
        deliveryId: requiredUuid(payload, "delivery_id"),
        alertId: requiredUuid(payload, "alert_id"),
        alertType: requiredString(payload, "alert_type", 1, 64),
        severity: requiredEnum(
          payload,
          "severity",
          ["info", "warning", "critical"] as const,
        ),
        messageKey: requiredString(payload, "message_key", 2, 128),
        binNumber: optionalBinNumber(payload),
        fillPercent: optionalFillPercent(payload),
      };
      await sendFirebaseAlert(readFirebaseServiceAccount(), alert);
      return jsonResponse({ ok: true });
    } catch (error) {
      return handleError(error, "send-alert-notification");
    }
  },
};
