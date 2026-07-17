// Extraída del proyecto original El Agua (nwgehorqgqshcgrjlogo), versión 1.
// verify_jwt = true. No requiere secretos adicionales (usa la service key inyectada).
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

// Elimina la cuenta del usuario en sesión (derecho de cancelación ARCO /
// LFPDPPP). El usuario llama con su JWT; la función usa la service key.
//
// ESTRATEGIA: anonimización en sitio (no hard-delete). El audit trail inmutable
// (payments/receipts/expenses/tariff_history con FK RESTRICT hacia users) impide
// borrar la fila; la ley permite cumplir la cancelación mediante bloqueo/
// disociación cuando existe deber de conservación contable. Por eso:
//  - se conserva la fila de public.users como "tumba" pero SIN PII,
//  - se desvincula su ficha del padrón (committee_members.user_id -> null),
//  - se borran sus objetos de Storage (avatar + INE),
//  - se deshabilita el login (baneo + scrub del correo en auth, liberándolo).
// Un TESORERO dueño de un comité se bloquea: primero debe transferir/eliminar
// el comité (evita dejarlo huérfano).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  const admin = createClient(SUPABASE_URL, SERVICE_KEY);

  const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  const { data: callerData } = await admin.auth.getUser(jwt);
  const caller = callerData?.user;
  if (!caller) return json({ error: "No autenticado" }, 401);
  const uid = caller.id;

  // 1. Guard: si administra un comité, no puede eliminar su cuenta todavía.
  const { data: owned } = await admin
    .from("committees").select("committee_id").eq("admin_id", uid).limit(1);
  if (owned && owned.length > 0) {
    return json({
      error:
        "Administras un comité. Antes de eliminar tu cuenta, transfiere la administración o pide al super usuario que elimine el comité.",
      code: "owns_committee",
    }, 409);
  }

  // 2. Rutas de INE para borrarlas de Storage.
  const { data: prof } = await admin
    .from("users").select("ine_front_path, ine_back_path").eq("user_id", uid).maybeSingle();

  // 3. Desvincular su(s) ficha(s) del padrón (se conserva el registro del comité).
  await admin.from("committee_members").update({ user_id: null }).eq("user_id", uid);

  // 4. Anular referencias nulleables sin valor de auditoría.
  await admin.from("anomaly_reports").update({ created_by_id: null }).eq("created_by_id", uid);

  // 5. Borrar datos de cuenta sin valor de auditoría (feed personal, tokens, solicitudes).
  await admin.from("device_tokens").delete().eq("user_id", uid);
  await admin.from("notifications").delete().eq("user_id", uid);
  await admin.from("committee_join_requests").delete().eq("user_id", uid);

  // 6. Borrar objetos de Storage (avatar + INE).
  try {
    const { data: avatarList } = await admin.storage.from("avatars").list(uid);
    if (avatarList && avatarList.length > 0) {
      await admin.storage.from("avatars").remove(avatarList.map((f) => `${uid}/${f.name}`));
    }
  } catch (_) { /* best-effort */ }
  const inePaths = [prof?.ine_front_path, prof?.ine_back_path].filter(Boolean) as string[];
  if (inePaths.length > 0) {
    try { await admin.storage.from("ine").remove(inePaths); } catch (_) { /* best-effort */ }
  }

  // 7. Anonimizar el perfil (se conserva la fila = tumba, por el audit trail).
  await admin.from("users").update({
    name: "Cuenta eliminada",
    email: null,
    phone: null,
    photo_url: null,
    pin_hash: null,
    ine_front_path: null,
    ine_back_path: null,
    ine_status: "none",
    active_committee_id: null,
    deleted_at: new Date().toISOString(),
  }).eq("user_id", uid);

  // 8. Deshabilitar el login: baneo prolongado + scrub del correo en auth
  //    (libera el correo real para un futuro re-registro y quita el PII de auth).
  const tombEmail = `deleted+${uid}@deleted.invalid`;
  await admin.auth.admin.updateUserById(uid, {
    email: tombEmail,
    password: crypto.randomUUID() + crypto.randomUUID(),
    ban_duration: "876000h",
    user_metadata: {},
  });

  return json({ ok: true });
});
