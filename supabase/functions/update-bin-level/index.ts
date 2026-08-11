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
  requiredEnum,
  requiredIdempotencyKey,
  requiredInteger,
  requiredNumber,
  requiredTimestamp,
} from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "none" }, async (request, context) => {
    try {
      const admin = asAdminClient(context.supabaseAdmin);
      const payload = await parseJsonObject(request, 4096);
      exactKeys(payload, [
        "bin_number",
        "fill_percent",
        "sensor_status",
        "reading_at",
        "idempotency_key",
      ]);
      const device = await authenticateDevice(
        request,
        admin,
        "update-bin-level",
      );
      const binNumber = requiredInteger(payload, "bin_number", 1, 4);
      const fillPercent = requiredNumber(payload, "fill_percent", 0, 100);
      const sensorStatus = requiredEnum(
        payload,
        "sensor_status",
        ["ok", "degraded", "error", "offline"] as const,
      );
      const readingAt = requiredTimestamp(payload, "reading_at");
      const idempotencyKey = requiredIdempotencyKey(payload);
      const { data: bin, error: binError } = await withTimeout(
        admin.from("bins").select("id").eq("device_id", device.id).eq(
          "bin_number",
          binNumber,
        ).eq("is_active", true).single(),
      );
      if (binError || !bin) {
        throw new ApiError(404, "bin_not_found", "The bin was not found");
      }
      const { data: reading, error } = await withTimeout(
        admin.from("bin_readings").upsert({
          bin_id: bin.id,
          fill_percent: fillPercent,
          sensor_status: sensorStatus,
          reading_at: readingAt,
          idempotency_key: idempotencyKey,
        }, { onConflict: "bin_id,idempotency_key", ignoreDuplicates: true })
          .select("id").maybeSingle(),
      );
      if (error) throw error;
      if (!reading) return jsonResponse({ ok: true, duplicate: true });
      const { error: updateError } = await withTimeout(
        admin.from("bins").update({
          current_fill_percent: fillPercent,
          last_reading_at: readingAt,
        }).eq("id", bin.id),
      );
      if (updateError) throw updateError;
      return jsonResponse({
        ok: true,
        duplicate: false,
        reading_id: reading.id,
      }, 201);
    } catch (error) {
      return handleError(error, "update-bin-level");
    }
  }),
};
