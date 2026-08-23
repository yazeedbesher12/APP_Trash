import { importPKCS8, SignJWT } from "jose";

export interface AlertDelivery {
  deliveryId: string;
  alertId: string;
  alertType: string;
  severity: "info" | "warning" | "critical";
  messageKey: string;
  binNumber: number | null;
  fillPercent: number | null;
}

export interface FirebaseServiceAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
}

interface CachedToken {
  value: string;
  expiresAt: number;
}

let cachedToken: CachedToken | null = null;

export function notificationText(alert: AlertDelivery): {
  title: string;
  body: string;
} {
  if (
    alert.alertType === "high_fill" && alert.binNumber !== null &&
    alert.fillPercent !== null
  ) {
    return {
      title: "WISBIN bin alert | تنبيه سلة وِزبِن",
      body: `Bin ${alert.binNumber} is ${alert.fillPercent}% full | ` +
        `السلة ${alert.binNumber} ممتلئة بنسبة ${alert.fillPercent}%`,
    };
  }
  return {
    title: "WISBIN alert | تنبيه وِزبِن",
    body: "The station needs attention | المحطة بحاجة إلى متابعة",
  };
}

export function buildFcmMessage(alert: AlertDelivery): Record<string, unknown> {
  const notification = notificationText(alert);
  return {
    topic: "wisbin_admin_alerts",
    notification,
    data: {
      route: "alerts",
      delivery_id: alert.deliveryId,
      alert_id: alert.alertId,
      alert_type: alert.alertType,
      severity: alert.severity,
      message_key: alert.messageKey,
      bin_number: alert.binNumber === null ? "" : String(alert.binNumber),
      fill_percent: alert.fillPercent === null ? "" : String(alert.fillPercent),
    },
    android: {
      priority: "high",
      collapse_key: `wisbin-alert-${alert.alertId}`,
      notification: {
        channel_id: "wisbin_alerts",
        tag: `wisbin-alert-${alert.alertId}`,
        sound: "default",
      },
    },
  };
}

export function readFirebaseServiceAccount(
  readEnvironment: (name: string) => string | undefined = Deno.env.get,
): FirebaseServiceAccount {
  const projectId = readEnvironment("FIREBASE_PROJECT_ID")?.trim() ?? "";
  const clientEmail = readEnvironment("FIREBASE_CLIENT_EMAIL")?.trim() ?? "";
  const privateKey = (readEnvironment("FIREBASE_PRIVATE_KEY") ?? "")
    .replaceAll("\\n", "\n")
    .trim();
  if (
    projectId !== "wisbin-notifications" ||
    !/^[^@\s]+@[^@\s]+\.iam\.gserviceaccount\.com$/.test(clientEmail) ||
    !privateKey.startsWith("-----BEGIN PRIVATE KEY-----") ||
    !privateKey.endsWith("-----END PRIVATE KEY-----")
  ) {
    throw new Error("firebase_configuration_invalid");
  }
  return { projectId, clientEmail, privateKey };
}

export async function firebaseAccessToken(
  account: FirebaseServiceAccount,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken !== null && cachedToken.expiresAt > now + 60) {
    return cachedToken.value;
  }
  const key = await importPKCS8(account.privateKey, "RS256");
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(account.clientEmail)
    .setSubject(account.clientEmail)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);

  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
    signal: AbortSignal.timeout(8000),
  });
  if (!response.ok) throw new Error("firebase_token_failed");
  const body: unknown = await response.json();
  if (
    body === null || typeof body !== "object" ||
    !("access_token" in body) || typeof body.access_token !== "string" ||
    !("expires_in" in body) || typeof body.expires_in !== "number"
  ) {
    throw new Error("firebase_token_invalid");
  }
  cachedToken = {
    value: body.access_token,
    expiresAt: now + body.expires_in,
  };
  return cachedToken.value;
}

export async function sendFirebaseAlert(
  account: FirebaseServiceAccount,
  alert: AlertDelivery,
): Promise<void> {
  const accessToken = await firebaseAccessToken(account);
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${account.projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        authorization: `Bearer ${accessToken}`,
        "content-type": "application/json; charset=utf-8",
      },
      body: JSON.stringify({ message: buildFcmMessage(alert) }),
      signal: AbortSignal.timeout(8000),
    },
  );
  if (!response.ok) throw new Error(`firebase_send_failed_${response.status}`);
}
