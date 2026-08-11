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
  optionalString,
  requiredEnum,
  requiredString,
} from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "none" }, async (request, context) => {
    try {
      const admin = asAdminClient(context.supabaseAdmin);
      const payload = await parseJsonObject(request, 8192);
      exactKeys(payload, ["command_id", "status"], [
        "result_details",
        "error_message",
      ]);
      const device = await authenticateDevice(
        request,
        admin,
        "report-command-result",
      );
      const commandId = requiredString(payload, "command_id", 36, 36);
      const status = requiredEnum(
        payload,
        "status",
        ["running", "succeeded", "failed"] as const,
      );
      const resultDetails = jsonObject(payload, "result_details");
      const errorMessage = optionalString(payload, "error_message", 500);
      if (status === "failed" && !errorMessage) {
        throw new ApiError(
          400,
          "invalid_payload",
          "error_message is required for failed commands",
        );
      }
      const { data: current, error: currentError } = await withTimeout(
        admin.from("device_commands").select("id, status").eq("id", commandId)
          .eq("device_id", device.id).maybeSingle(),
      );
      if (currentError) throw currentError;
      if (!current) {
        throw new ApiError(
          404,
          "command_not_found",
          "The command was not found",
        );
      }
      const allowed = current.status === "claimed"
        ? ["running", "succeeded", "failed"]
        : current.status === "running"
        ? ["succeeded", "failed"]
        : [];
      if (!allowed.includes(status)) {
        throw new ApiError(
          409,
          "invalid_command_transition",
          "The command state has changed",
        );
      }
      const now = new Date().toISOString();
      const changes: Record<string, unknown> = { status };
      if (status === "running") changes.started_at = now;
      if (status === "succeeded" || status === "failed") {
        changes.completed_at = now;
        changes.result_details = resultDetails;
        changes.error_message = status === "failed" ? errorMessage : null;
      }
      const { data: updated, error } = await withTimeout(
        admin.from("device_commands").update(changes).eq("id", commandId).eq(
          "device_id",
          device.id,
        ).eq("status", current.status).select(
          "id, status, started_at, completed_at",
        ).maybeSingle(),
      );
      if (error) throw error;
      if (!updated) {
        throw new ApiError(
          409,
          "invalid_command_transition",
          "The command state has changed",
        );
      }
      return jsonResponse({ ok: true, command: updated });
    } catch (error) {
      return handleError(error, "report-command-result");
    }
  }),
};
