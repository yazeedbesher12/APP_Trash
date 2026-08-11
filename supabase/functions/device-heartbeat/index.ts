import "@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "@supabase/server";
import { asAdminClient, authenticateDevice } from "../_shared/device_auth.ts";
import {
  handleError,
  jsonResponse,
  parseJsonObject,
  withTimeout,
} from "../_shared/http.ts";
import {
  exactKeys,
  optionalString,
  requiredEnum,
} from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "none" }, async (request, context) => {
    try {
      const admin = asAdminClient(context.supabaseAdmin);
      const payload = await parseJsonObject(request, 4096);
      exactKeys(payload, ["state"], [
        "firmware_version",
        "gateway_version",
        "last_known_error",
      ]);
      const device = await authenticateDevice(
        request,
        admin,
        "device-heartbeat",
      );
      const state = requiredEnum(
        payload,
        "state",
        ["online", "offline", "busy", "maintenance", "error"] as const,
      );
      const firmwareVersion = optionalString(payload, "firmware_version", 64);
      const gatewayVersion = optionalString(payload, "gateway_version", 64);
      const lastKnownError = optionalString(payload, "last_known_error", 500);
      const { error } = await withTimeout(
        admin.from("devices").update({
          state,
          last_heartbeat_at: new Date().toISOString(),
          firmware_version: firmwareVersion,
          gateway_version: gatewayVersion,
          last_known_error: lastKnownError,
        }).eq("id", device.id),
      );
      if (error) throw error;
      return jsonResponse({ ok: true, accepted_at: new Date().toISOString() });
    } catch (error) {
      return handleError(error, "device-heartbeat");
    }
  }),
};
