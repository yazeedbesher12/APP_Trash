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
  canonicalBins,
  exactKeys,
  optionalString,
  requiredBoolean,
  requiredEnum,
  requiredIdempotencyKey,
  requiredNumber,
  requiredTimestamp,
  requiredWasteType,
} from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "none" }, async (request, context) => {
    try {
      const admin = asAdminClient(context.supabaseAdmin);
      const payload = await parseJsonObject(request);
      exactKeys(payload, [
        "waste_type",
        "ai_confidence",
        "classification_result",
        "operation_status",
        "succeeded",
        "classified_at",
        "idempotency_key",
      ], [
        "operation_started_at",
        "operation_completed_at",
        "hardware_error_code",
        "hardware_error_message",
      ]);
      const device = await authenticateDevice(
        request,
        admin,
        "ingest-waste-event",
      );
      const wasteType = requiredWasteType(payload);
      const confidence = requiredNumber(payload, "ai_confidence", 0, 1);
      const classificationResult = requiredEnum(
        payload,
        "classification_result",
        ["classified", "low_confidence", "fallback"] as const,
      );
      const operationStatus = requiredEnum(
        payload,
        "operation_status",
        ["classified", "routing", "completed", "failed"] as const,
      );
      const succeeded = requiredBoolean(payload, "succeeded");
      const classifiedAt = requiredTimestamp(payload, "classified_at");
      const startedAt = payload.operation_started_at
        ? requiredTimestamp(payload, "operation_started_at")
        : null;
      const completedAt = payload.operation_completed_at
        ? requiredTimestamp(payload, "operation_completed_at")
        : null;
      const errorCode = optionalString(payload, "hardware_error_code", 64);
      const errorMessage = optionalString(
        payload,
        "hardware_error_message",
        500,
      );
      const idempotencyKey = requiredIdempotencyKey(payload);
      if (
        succeeded &&
        (operationStatus !== "completed" || !completedAt || errorCode ||
          errorMessage)
      ) {
        throw new ApiError(
          400,
          "invalid_hardware_completion",
          "Successful events require a completed hardware workflow",
        );
      }
      const { data: bin, error: binError } = await withTimeout(
        admin.from("bins").select("id").eq("device_id", device.id).eq(
          "bin_number",
          canonicalBins[wasteType],
        ).eq("waste_type", wasteType).eq("is_active", true).single(),
      );
      if (binError || !bin) {
        throw new ApiError(
          409,
          "canonical_bin_unavailable",
          "The destination bin is unavailable",
        );
      }
      const row = {
        device_id: device.id,
        destination_bin_id: bin.id,
        waste_type: wasteType,
        ai_confidence: confidence,
        classification_result: classificationResult,
        operation_status: operationStatus,
        succeeded,
        hardware_error_code: errorCode,
        hardware_error_message: errorMessage,
        classified_at: classifiedAt,
        operation_started_at: startedAt,
        operation_completed_at: completedAt,
        idempotency_key: idempotencyKey,
      };
      const { data: inserted, error } = await withTimeout(
        admin.from("waste_events").upsert(row, {
          onConflict: "device_id,idempotency_key",
          ignoreDuplicates: true,
        }).select("id, created_at").maybeSingle(),
      );
      if (error) throw error;
      if (inserted) {
        return jsonResponse(
          { ok: true, duplicate: false, event: inserted },
          201,
        );
      }
      const { data: existing, error: existingError } = await withTimeout(
        admin.from("waste_events").select("id, created_at").eq(
          "device_id",
          device.id,
        ).eq("idempotency_key", idempotencyKey).single(),
      );
      if (existingError) throw existingError;
      return jsonResponse({ ok: true, duplicate: true, event: existing });
    } catch (error) {
      return handleError(error, "ingest-waste-event");
    }
  }),
};
