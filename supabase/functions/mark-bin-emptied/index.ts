import "@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "@supabase/server";
import { asAdminClient } from "../_shared/device_auth.ts";
import {
  ApiError,
  handleError,
  jsonResponse,
  parseJsonObject,
  withTimeout,
} from "../_shared/http.ts";
import {
  exactKeys,
  requiredIdempotencyKey,
  requiredUuid,
} from "../_shared/validation.ts";

export default {
  fetch: withSupabase({ auth: "user" }, async (request, context) => {
    try {
      const payload = await parseJsonObject(request, 2048);
      exactKeys(payload, ["device_id", "bin_id", "idempotency_key"]);
      const deviceId = requiredUuid(payload, "device_id");
      const binId = requiredUuid(payload, "bin_id");
      const idempotencyKey = requiredIdempotencyKey(payload);

      const { data: profile, error: profileError } = await withTimeout(
        context.supabase.from("profiles").select("id").eq(
          "is_active",
          true,
        ).maybeSingle(),
      );
      if (profileError || !profile) {
        throw new ApiError(
          403,
          "administrator_required",
          "An active administrator is required",
        );
      }

      const admin = asAdminClient(context.supabaseAdmin);
      const { data, error } = await withTimeout(
        admin.rpc("mark_bin_emptied", {
          p_device_id: deviceId,
          p_bin_id: binId,
          p_idempotency_key: idempotencyKey,
        }),
      );
      if (error?.code === "P0002") {
        throw new ApiError(404, "bin_not_found", "The bin was not found");
      }
      if (error) throw error;

      const result = Array.isArray(data) ? data[0] : data;
      return jsonResponse({ ok: true, ...result });
    } catch (error) {
      return handleError(error, "mark-bin-emptied");
    }
  }),
};
