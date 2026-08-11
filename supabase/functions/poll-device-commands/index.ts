import "@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "@supabase/server";
import { asAdminClient, authenticateDevice } from "../_shared/device_auth.ts";
import {
  handleError,
  jsonResponse,
  parseJsonObject,
  withTimeout,
} from "../_shared/http.ts";
import { exactKeys } from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "none" }, async (request, context) => {
    try {
      const admin = asAdminClient(context.supabaseAdmin);
      const payload = await parseJsonObject(request, 1024);
      exactKeys(payload, []);
      const device = await authenticateDevice(
        request,
        admin,
        "poll-device-commands",
      );
      const now = new Date().toISOString();
      const { data: candidates, error } = await withTimeout(
        admin.from("device_commands").select("id").eq("device_id", device.id)
          .eq("status", "queued").gt("expires_at", now).order("created_at")
          .limit(5),
      );
      if (error) throw error;
      for (const candidate of candidates ?? []) {
        const { data: claimed, error: claimError } = await withTimeout(
          admin.from("device_commands").update({
            status: "claimed",
            claimed_at: now,
          }).eq("id", candidate.id).eq("device_id", device.id).eq(
            "status",
            "queued",
          ).gt("expires_at", now).select(
            "id, command_type, parameters, created_at, expires_at, claimed_at",
          ).maybeSingle(),
        );
        if (claimError) throw claimError;
        if (claimed) return jsonResponse({ ok: true, command: claimed });
      }
      return jsonResponse({ ok: true, command: null });
    } catch (error) {
      return handleError(error, "poll-device-commands");
    }
  }),
};
