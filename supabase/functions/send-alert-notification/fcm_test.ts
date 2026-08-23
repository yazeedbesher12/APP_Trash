import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  buildFcmMessage,
  notificationText,
  readFirebaseServiceAccount,
} from "./fcm.ts";

const alert = {
  deliveryId: "90000000-0000-4000-8000-000000000010",
  alertId: "90000000-0000-4000-8000-000000000011",
  alertType: "high_fill",
  severity: "critical" as const,
  messageKey: "alerts.high_fill",
  binNumber: 4,
  fillPercent: 100,
};

Deno.test("builds the bilingual WISBIN topic message", () => {
  const message = buildFcmMessage(alert);
  assertEquals(message.topic, "wisbin_admin_alerts");
  assertEquals(
    (message.data as Record<string, string>).route,
    "alerts",
  );
  assertEquals(
    (message.android as Record<string, unknown>).priority,
    "high",
  );
  assertEquals(notificationText(alert).body.includes("السلة 4"), true);
});

Deno.test("service account configuration is strict", () => {
  const values: Record<string, string> = {
    FIREBASE_PROJECT_ID: "wisbin-notifications",
    FIREBASE_CLIENT_EMAIL: "firebase-adminsdk@example.iam.gserviceaccount.com",
    FIREBASE_PRIVATE_KEY:
      "-----BEGIN PRIVATE KEY-----\\nplaceholder\\n-----END PRIVATE KEY-----",
  };
  assertEquals(
    readFirebaseServiceAccount((name) => values[name]).projectId,
    "wisbin-notifications",
  );
  assertThrows(() =>
    readFirebaseServiceAccount((name) =>
      name === "FIREBASE_PROJECT_ID" ? "another-project" : values[name]
    )
  );
});
