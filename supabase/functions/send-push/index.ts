// Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 8.
// verify_jwt = false (autenticación propia por header x-push-secret).
// Secretos requeridos: PUSH_HOOK_SECRET, FCM_SERVICE_ACCOUNT (JSON del service account).
// ⚠️ AL ADAPTAR: channel_id "el_agua_default" y el título default "El Agua"
//    deben coincidir con la marca/canal de la app nueva (ver lib/core/push/).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes.buffer;
}

function base64url(input: ArrayBuffer | string): string {
  let raw: string;
  if (typeof input === "string") {
    raw = btoa(input);
  } else {
    const bytes = new Uint8Array(input);
    let s = "";
    for (const b of bytes) s += String.fromCharCode(b);
    raw = btoa(s);
  }
  return raw.replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function getAccessToken(sa: Record<string, string>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", typ: "JWT" };
  const claim = {
    iss: sa.client_email,
    scope: FCM_SCOPE,
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  };
  const unsigned = `${base64url(JSON.stringify(header))}.${base64url(JSON.stringify(claim))}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  const jwt = `${unsigned}.${base64url(sig)}`;
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  const json = await res.json();
  if (!res.ok) throw new Error("oauth " + res.status + ": " + JSON.stringify(json));
  return json.access_token;
}

Deno.serve(async (req) => {
  const secret = Deno.env.get("PUSH_HOOK_SECRET");
  if (!secret || req.headers.get("x-push-secret") !== secret) {
    return new Response("unauthorized", { status: 401 });
  }

  try {
    const saRaw = Deno.env.get("FCM_SERVICE_ACCOUNT");
    if (!saRaw) {
      return new Response(JSON.stringify({ skipped: "no FCM_SERVICE_ACCOUNT" }), { status: 200 });
    }

    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return new Response("bad json", { status: 400 });
    }
    const rec = (body.record ?? body) as Record<string, unknown>;
    const userId = rec.user_id as string | undefined;
    const title = (rec.title as string) ?? "El Agua";
    const msgBody = (rec.description as string) ?? "";
    if (!userId) return new Response(JSON.stringify({ skipped: "no user_id" }), { status: 200 });

    // ¿Aviso importante/persistente? Entonces la notificación va sticky.
    const recData = (rec.data ?? {}) as Record<string, unknown>;
    const important = recData.important === true || recData.important === "true";

    const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
    const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const restHeaders = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` };

    const tokensRes = await fetch(
      `${SUPABASE_URL}/rest/v1/device_tokens?user_id=eq.${userId}&select=token`,
      { headers: restHeaders },
    );
    const tokenRows = await tokensRes.json();
    const tokens: string[] = Array.isArray(tokenRows)
      ? tokenRows.map((r: { token: string }) => r.token)
      : [];
    if (tokens.length === 0) {
      return new Response(JSON.stringify({ sent: 0, total: 0 }), { status: 200 });
    }

    const sa = JSON.parse(saRaw);
    const accessToken = await getAccessToken(sa);
    const endpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

    const dataPayload: Record<string, string> = {
      type: String(rec.type ?? ""),
      notification_id: String(rec.notification_id ?? ""),
      committee_id: String(rec.committee_id ?? ""),
      important: String(important),
    };

    const androidNotification: Record<string, unknown> = { channel_id: "el_agua_default" };
    if (important) {
      androidNotification.sticky = true;
      androidNotification.notification_priority = "PRIORITY_MAX";
    }

    let sent = 0;
    const errors: string[] = [];
    for (const token of tokens) {
      const r = await fetch(endpoint, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token,
            notification: { title, body: msgBody },
            android: {
              priority: "HIGH",
              notification: androidNotification,
            },
            data: dataPayload,
          },
        }),
      });
      if (r.ok) {
        sent++;
      } else {
        const errText = await r.text();
        errors.push(r.status + ": " + errText.slice(0, 200));
        if (r.status === 404 || errText.includes("UNREGISTERED") || errText.includes("NOT_FOUND")) {
          await fetch(
            `${SUPABASE_URL}/rest/v1/device_tokens?token=eq.${encodeURIComponent(token)}`,
            { method: "DELETE", headers: restHeaders },
          );
        }
      }
    }

    return new Response(JSON.stringify({ sent, total: tokens.length, errors }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (e) {
    console.error("send-push error", e);
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
