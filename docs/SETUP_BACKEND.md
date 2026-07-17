# Configuración del backend nuevo (Supabase + Firebase) — Inquilino Tolotec

> Runbook de la Fase 1. Actualízalo conforme se completen pasos.
> Estado 2026-07-05: **réplica base + DELTAS de dominio APLICADOS y VERIFICADOS en `rlrgrorwhekbyvhcbrbw`.**
> Base: 47 migraciones (043 saltada; 045 sin candado 1:1 + drop de `committees_admin_write`;
> URL nueva en 024; marca en 033/034), Edge Functions `invite-member`/`send-push` (verify_jwt=false)/
> `delete-account` ACTIVE con marca nueva y canal `inquilino_default`, secreto `push_hook_secret`
> en el Vault, `app_config.dart` apuntando al proyecto nuevo con `useSupabase=true`.
> Deltas (migr. 049–055): 7 periodicidades en `billing_frequency`; cuota por habitante en
> `committee_members` (`billing_amount`/`billing_frequency`/`next_due_date`/`billing_end_date` +
> índice único parcial de `user_id` + `handle_new_user` reescrita); `users.reminder_days_before`;
> `tariff_history.member_id`; tabla + bucket privado `contracts` con RLS; tipos `payment_due_soon`/
> `payment_due_today`; extensión `pg_cron` + job `payment-reminders-daily` (14:00 UTC) + trigger
> `trg_advance_next_due` que recorre el vencimiento al registrar pago.
> Advisors tras los deltas: security solo con los WARN heredados (helpers RLS `SECURITY DEFINER`
> ejecutables por `authenticated` + `pg_net` en public), performance solo INFO `unused_index`
> (base sin tráfico). Ninguna función nueva quedó expuesta (todas con `revoke execute`).
> Paso C (secretos de Edge Functions) ✅ HECHO — verificado 2026-07-09 por los logs de `send-push`
> (200 con ~400-600 ms = FCM real). PENDIENTE (solo manual de José): paso A.3 (Auth del dashboard),
> si es que no se hizo ya junto con los secretos.

## Qué hay ya en el repo (extraído de El Agua, solo lectura)

- [supabase/migrations/](../supabase/migrations/) — las 47 migraciones útiles del proyecto original
  (`001`–`043` + `044`–`048` que eran `p1`…`p5`/`account_deletion`), en orden de aplicación.
  Se excluyeron a propósito: `loadtest_seed_synthetic_committee` y `loadtest_cleanup_synthetic_data`
  (datos sintéticos de una prueba de carga, no esquema).
- [supabase/functions/](../supabase/functions/) — `invite-member`, `send-push`, `delete-account`.
  Se excluyó `smtp-test` (función de diagnóstico). `verify_jwt`: invite-member ✅, delete-account ✅,
  send-push ❌ (usa header `x-push-secret`).

### Línea base del proyecto original (para verificar la réplica)

Tras aplicar todo al proyecto nuevo, estos conteos deben coincidir (consulta en
`docs/SETUP_BACKEND.md` §verificación): **18 tablas public, 53 políticas public,
7 políticas storage, 15 triggers public, 1 trigger en auth (`on_auth_user_created`),
27 funciones public**. Extensiones: `pg_net`, `pgcrypto`, `supabase_vault`, `uuid-ossp`,
`pg_stat_statements` (+ `plpgsql`). Vault: 1 secreto `push_hook_secret`.
Buckets: `avatars` (público, 5 MB, jpeg/png/webp) y `ine` (privado) — los crean las
migraciones 011 y 029.

## Pasos MANUALES (José) — en este orden

### A. Supabase (~3 min)
1. https://supabase.com/dashboard → **New project** en la organización actual
   (`btefmsjtlwuconkxpmwk`). Nombre sugerido: `inquilino-tolotec`. Región: la misma
   que El Agua. Guarda la contraseña de la BD en tu gestor.
2. Pásale a Claude el **project ref** (los 20 caracteres de la URL `https://<ref>.supabase.co`).
3. Ajustes de Auth en el dashboard del proyecto NUEVO (igual que El Agua):
   - Authentication → Sign In / Providers → **desactivar "Confirm email"**.
   - Authentication → Emails → plantilla **Reset password**: usar el código `{{ .Token }}`
     (OTP de 6 dígitos) en lugar del enlace, como en El Agua.
   - Authentication → Passwords → **activar Leaked Password Protection**.
     *(DIFERIDO 2026-07-05: es función de plan de paga; se activará cuando la app genere ingresos.)*
4. (Opcional, cuando haya dominio de correo) SMTP custom con Resend para
   `inquilino.tolotec.com` y secretos `RESEND_API_KEY`/`RESEND_FROM` en Edge Functions.
   Sin esto, el correo de invitación cae al de Supabase Auth (funciona, con límite de tasa).

### B. Firebase (~5 min)
1. https://console.firebase.google.com → **Agregar proyecto** (ej. `inquilino-tolotec`).
2. Agregar app **Android** con paquete **`inquilino.tolotec.android`**
   (Claude cambiará `applicationId`/`namespace` en `android/app/build.gradle.kts` a ese valor).
3. Descargar **google-services.json** y reemplazar `android/app/google-services.json`
   (y borrar la copia suelta de la raíz del repo).
4. Configuración del proyecto → **Cuentas de servicio** → *Generar nueva clave privada*.
   Guardar el JSON FUERA del repo (`.gitignore` ya bloquea `*-firebase-adminsdk-*.json`).
   Ese JSON es el valor del secreto `FCM_SERVICE_ACCOUNT`.

### C. Secretos de Edge Functions (cuando Claude lo pida, tras desplegar)
En el dashboard del proyecto nuevo → Edge Functions → Secrets:
- `PUSH_HOOK_SECRET` = el valor aleatorio que Claude genere (debe ser EL MISMO que el
  secreto `push_hook_secret` del Vault, que Claude crea por SQL).
- `FCM_SERVICE_ACCOUNT` = el contenido del JSON del paso B.4.
- (Opcional) `RESEND_API_KEY`, `RESEND_FROM`.

## Pasos de CLAUDE (tras recibir el project ref)

1. Actualizar [.mcp.json](../.mcp.json) con el `project_ref` nuevo → **reiniciar la sesión**
   de Claude Code para que el MCP se reconecte. ⚠️ Hasta entonces el MCP apunta a
   PRODUCCIÓN de El Agua (`nwgehorqgqshcgrjlogo`): ahí solo lectura, nunca DDL.
2. Aplicar las migraciones de `supabase/migrations/` en orden con `apply_migration`,
   con estos AJUSTES para el modelo nuevo (1 admin : N inmuebles):
   - **024**: cambiar la URL hardcodeada de `send-push` a `https://<ref-nuevo>.supabase.co`.
   - **034**: cambiar el texto "verificado por El Agua" a la marca nueva.
   - **043**: **SALTARLA COMPLETA** (imponía el 1:1 tesorero-comité). Sus políticas
     INSERT/UPDATE/DELETE las reescribe la 045 de todos modos.
   - **045**: en `committees_admin_insert`, QUITAR la condición
     `and not exists (select 1 from public.committees c2 where c2.admin_id = ...)`
     (esa cláusula era el candado 1:1).
3. Desplegar `invite-member`, `send-push` (con `verify_jwt=false`) y `delete-account`
   con `deploy_edge_function`, adaptando marca/textos ("El Agua" → "Inquilino TOLOTEC",
   `elagua.tolotec.com` → `inquilino.tolotec.com`, `RESEND_FROM` default).
4. Generar un secreto aleatorio y crearlo en el Vault:
   `select vault.create_secret('<valor>', 'push_hook_secret');` — y pedir a José que
   ponga el MISMO valor en el secreto `PUSH_HOOK_SECRET` de Edge Functions (paso C).
5. Verificación: comparar los conteos contra la línea base de arriba, correr
   `get_advisors` (security + performance) y confirmar 0 hallazgos accionables.
6. Actualizar defaults de [lib/core/app_config.dart](../lib/core/app_config.dart)
   (URL + publishable key del proyecto nuevo, `get_publishable_keys`) y
   `applicationId`/`namespace` en `android/app/build.gradle.kts`.
7. Registrar aquí y en CLAUDE.md el ref nuevo y lo completado.

## Deltas de esquema de Inquilino Tolotec (migr. 049–055) — HECHO 2026-07-05

Aplicados y verificados sobre la réplica base. En orden:

- **049** — extiende el ENUM `billing_frequency` a las 7 periodicidades (agrega
  `daily`, `weekly`, `biweekly`, `semiannual`, `annual`; conserva `monthly`/`bimonthly`/
  `quarterly`). En migración aparte porque un valor de enum recién creado no puede usarse
  en la misma transacción.
- **050** — cuota POR HABITANTE en `committee_members` (`billing_amount`, `billing_frequency`,
  `next_due_date`, `billing_end_date`); índice único parcial `uq_committee_members_user`
  (una cuenta = un inmueble); `handle_new_user` reescrita para autovincular UNA sola ficha
  (si no, el índice único rompería el signup de un correo presente en dos inmuebles).
- **051** — `users.reminder_days_before smallint not null default 3` (global del admin).
- **052** — `tariff_history.member_id` para historial de cuota por habitante; `notify_tariff_changed`
  avisa solo al habitante afectado cuando `member_id` está presente (legado = a todos si NULL).
- **053** — tabla `contracts` + bucket privado `contracts` (carpeta = `member_id`). RLS: staff
  con INE aprobada escribe, habitante dueño y staff leen, super salta todo. Una política
  permisiva por acción; helpers set-based en el SELECT.
- **054** — tipos `payment_due_soon`/`payment_due_today` en `notification_type` (los cubre
  `trg_notify_push`). Migración aparte por la misma razón que 049.
- **055** — `add_billing_period(date, billing_frequency)` (helper de avance), trigger
  `trg_advance_next_due` (al INSERT en `payments` recorre `next_due_date` un periodo),
  `enqueue_payment_reminders()` (idempotente; notifica a habitante y admin; Diaria = mismo día,
  otras = `reminder_days_before` antes y el día; se detiene si inactivo o tras `billing_end_date`),
  `create extension pg_cron` + job `payment-reminders-daily` a las `0 14 * * *` (UTC ≈ 08:00 México).

Todas las funciones nuevas llevan `revoke execute` de `public/anon/authenticated` (no quedan
expuestas por RPC). Verificación funcional: `add_billing_period` con las 7 periodicidades
(incluye clamp de fin de mes 31-ene→28-feb) y `enqueue_payment_reminders()` en vacío = 0 sin error.

**Pendiente en la app (Fase 2), no en el backend:** el enum Dart `BillingFrequency`
([lib/models/enums.dart](../lib/models/enums.dart)) aún trae 3 valores; ampliarlo a 7 y mapear
las columnas nuevas de `committee_members`/`contracts`/`tariff_history` en modelos y repos.
