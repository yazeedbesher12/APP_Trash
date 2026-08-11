import "@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "@supabase/server";
import { asAdminClient, authenticateDevice } from "../_shared/device_auth.ts";
import {
  ApiError,
  handleError,
  jsonResponse,
  parseJsonObject,
  withTimeout,
} from "../_shared/http.ts";
import {
  exactKeys,
  jsonObject,
  requiredEnum,
  requiredIdempotencyKey,
  requiredInteger,
  requiredString,
} from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "none" }, async (request, context) => {
    try {
      const admin = asAdminClient(context.supabaseAdmin);
      const payload = await parseJsonObject(request, 8192);
      exactKeys(payload, [
        "alert_type",
        "severity",
        "message_key",
        "idempotency_key",
      ], ["bin_number", "details"]);
      const device = await authenticateDevice(request, admin, "ingest-alert");
      const alertType = requiredString(payload, "alert_type", 1, 64);
      const severity = requiredEnum(
        payload,
        "severity",
        ["info", "warning", "critical"] as const,
      );
      const messageKey = requiredString(payload, "message_key", 2, 128);
      if (!/^[a-z][a-z0-9_.-]+$/.test(messageKey)) {
        throw new ApiError(400, "invalid_payload", "message_key is invalid");
      }
      const details = jsonObject(payload, "details");
      const idempotencyKey = requiredIdempotencyKey(payload);
      let binId: string | null = null;
      if (payload.bin_number !== undefined) {
        const binNumber = requiredInteger(payload, "bin_number", 1, 4);
        const { data: bin, error: binError } = await withTimeout(
          admin.from("bins").select("id").eq("device_id", device.id).eq(
            "bin_number",
            binNumber,
          ).single(),
        );
        if (binError || !bin) {
          throw new ApiError(404, "bin_not_found", "The bin was not found");
        }
        binId = bin.id;
      }
      const { data: inserted, error } = await withTimeout(
        admin.from("alerts").upsert({
          device_id: device.id,
          bin_id: binId,
          alert_type: alertType,
          severity,
          message_key: messageKey,
          details,
          idempotency_key: idempotencyKey,
        }, { onConflict: "device_id,idempotency_key", ignoreDuplicates: true })
          .select("id, created_at").maybeSingle(),
      );
      if (error) throw error;
      if (inserted) {
        return jsonResponse(
          { ok: true, duplicate: false, alert: inserted },
          201,
        );
      }
      const { data: existing, error: existingError } = await withTimeout(
        admin.from("alerts").select("id, created_at").eq("device_id", device.id)
          .eq("idempotency_key", idempotencyKey).single(),
      );
      if (existingError) throw existingError;
      return jsonResponse({ ok: true, duplicate: true, alert: existing });
    } catch (error) {
      return handleError(error, "ingest-alert");
    }
  }),
};
