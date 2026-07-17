// Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 10.
// verify_jwt = true. Secretos opcionales: RESEND_API_KEY, RESEND_FROM.
// ⚠️ AL ADAPTAR: la marca del correo HTML ("El Agua", elagua.tolotec.com, colores)
//    y RESEND_FROM deben cambiar a Inquilino TOLOTEC / inquilino.tolotec.com.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// Crea la cuenta de app de un vecino (rol member) con la llave de servicio, SIN
// exponerla al cliente. El tesorero/vocal llama con su JWT. La autovinculación
// (trigger handle_new_user) engancha la ficha del padrón por correo.
//
// CORREO (unificado en Resend): el correo de invitación se manda DIRECTO por la
// API de Resend (HTTP) con la marca de El Agua y la contraseña temporal. Si por
// alguna razón falta RESEND_API_KEY, se cae con elegancia al correo de "crea tu
// contraseña" de Supabase Auth (que también usa Resend como SMTP del panel).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY") ?? "";
const RESEND_FROM = Deno.env.get("RESEND_FROM") ?? "El Agua <noreply@send.elagua.tolotec.com>";

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function tempPassword(): string {
  const chars = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
  let p = "";
  const arr = new Uint32Array(8);
  crypto.getRandomValues(arr);
  for (const n of arr) p += chars[n % chars.length];
  return p;
}

function escapeHtml(s: string): string {
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    .replace(/\"/g, "&quot;");
}

function inviteHtml(name: string, committee: string, email: string, password: string): string {
  const saludo = name ? `Hola ${escapeHtml(name)},` : "Hola,";
  const comite = committee ? ` del comité <strong>${escapeHtml(committee)}</strong>` : "";
  return `<!doctype html><html lang="es"><body style="margin:0;background:#f3f4f6;font-family:Arial,Helvetica,sans-serif;color:#111827">
  <div style="max-width:480px;margin:0 auto;padding:24px">
    <div style="background:#0F766E;border-radius:16px 16px 0 0;padding:24px;text-align:center">
      <h1 style="color:#fff;margin:0;font-size:22px">El Agua</h1>
    </div>
    <div style="background:#fff;border-radius:0 0 16px 16px;padding:24px">
      <p style="font-size:16px">${saludo}</p>
      <p style="font-size:16px;line-height:1.5">Tu comité de agua${comite} te dio de alta en <strong>El Agua</strong>, la app para ver tus pagos, recibos y avisos.</p>
      <p style="font-size:16px;margin-bottom:6px">Entra con estos datos:</p>
      <div style="background:#f0fdfa;border:1px solid #99f6e4;border-radius:12px;padding:16px;font-size:16px">
        <div>Correo: <strong>${escapeHtml(email)}</strong></div>
        <div style="margin-top:6px">Contraseña temporal: <strong style="letter-spacing:1px">${escapeHtml(password)}</strong></div>
      </div>
      <p style="font-size:15px;color:#374151;line-height:1.5;margin-top:16px">Al entrar, cámbiala por una contraseña tuya en <strong>Perfil → Seguridad</strong>. Si no esperabas este correo, puedes ignorarlo.</p>
    </div>
    <p style="text-align:center;color:#9ca3af;font-size:12px;margin-top:16px">El Agua — elagua.tolotec.com</p>
  </div></body></html>`;
}

async function sendViaResend(to: string, subject: string, html: string): Promise<string | undefined> {
  if (!RESEND_API_KEY) return "RESEND_API_KEY ausente";
  try {
    const res = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ from: RESEND_FROM, to, subject, html }),
    });
    if (!res.ok) return `${res.status}: ${await res.text()}`;
    return undefined;
  } catch (e) {
    return String(e);
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const admin = createClient(SUPABASE_URL, SERVICE_KEY);

  const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  const { data: callerData } = await admin.auth.getUser(jwt);
  const caller = callerData?.user;
  if (!caller) return json({ error: "No autenticado" }, 401);

  let body: { email?: string; name?: string; committeeId?: string };
  try { body = await req.json(); } catch { return json({ error: "body" }, 400); }
  const email = (body.email ?? "").trim().toLowerCase();
  const name = (body.name ?? "").trim();
  const committeeId = body.committeeId ?? "";
  if (!email || !committeeId) return json({ error: "Faltan datos" }, 400);

  // El llamante debe ser staff (admin o vocal) del comité.
  const { data: committee } = await admin
    .from("committees").select("admin_id, name").eq("committee_id", committeeId).single();
  let allowed = committee?.admin_id === caller.id;
  if (!allowed) {
    const { data: role } = await admin
      .from("committee_roles").select("role")
      .eq("committee_id", committeeId).eq("user_id", caller.id).maybeSingle();
    allowed = !!role && ["admin", "vocal"].includes(role.role);
  }
  if (!allowed) return json({ error: "No autorizado" }, 403);

  const committeeName = (committee?.name as string) ?? "";
  const password = tempPassword();
  const { error } = await admin.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { name, role_default: "member" },
  });

  if (error) {
    // El correo ya tenía cuenta: solo vincular la ficha del padrón.
    const { data: existing } = await admin
      .from("users").select("user_id").eq("email", email).maybeSingle();
    if (existing?.user_id) {
      await admin.from("committee_members")
        .update({ user_id: existing.user_id })
        .eq("committee_id", committeeId).is("user_id", null).ilike("email", email);
      return json({ ok: true, alreadyExisted: true, emailed: false });
    }
    return json({ error: error.message }, 400);
  }

  // Correo de invitación con la marca de El Agua, vía Resend (HTTP).
  let emailed = false;
  let emailError: string | undefined;
  emailError = await sendViaResend(
    email,
    "Bienvenido a El Agua",
    inviteHtml(name, committeeName, email, password),
  );
  if (!emailError) {
    emailed = true;
  } else {
    // Respaldo: correo de "crea tu contraseña" vía Supabase Auth (SMTP del panel).
    try {
      const anon = createClient(SUPABASE_URL, ANON_KEY);
      const { error: mailErr } = await anon.auth.resetPasswordForEmail(email);
      if (!mailErr) { emailed = true; emailError = undefined; }
    } catch (_) { /* deja emailError del intento Resend */ }
  }

  return json({ ok: true, tempPassword: password, emailed, emailError });
});
