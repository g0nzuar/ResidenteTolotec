# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Qué es esto

**AguaAdmin** es una app Flutter (Android primero, luego iOS y Web PWA) para **tesoreros de comités autónomos de agua potable en México**. El cliente que paga y decide es el **tesorero**, no el vecino. La app **registra y reporta pagos; nunca toca dinero** (no es pasarela de pagos) — esto es una decisión de producto fija, no una limitación temporal.

Los tres documentos en la raíz son la fuente de verdad del producto y la arquitectura planeada:
- [AguaAdmin_Brief_para_Claude_Code.md](AguaAdmin_Brief_para_Claude_Code.md) — brief de producto, usuario, anti-features.
- [RESUMEN_EJECUTIVO.md](RESUMEN_EJECUTIVO.md) — roles, MVP, modelo de datos resumido.
- [ANALISIS_ARQUITECTURA_MVP.md](ANALISIS_ARQUITECTURA_MVP.md) — arquitectura por capas, esquema SQL de 10 tablas, servicios, flujos críticos. **Documento vivo: actualízalo cuando cambien decisiones de arquitectura.**

Lee el brief completo antes de implementar features de producto.

## Stack elegido

Decisiones tomadas sobre las opciones abiertas del plan (state mgmt y DB local estaban "por decidir"):

- **State management: Riverpod** (`flutter_riverpod`). Providers en [lib/providers/](lib/providers/).
- **Routing: go_router** con redirección por rol — ver [lib/core/router/app_router.dart](lib/core/router/app_router.dart).
- **Capa de datos: patrón repositorio.** La UI depende solo de las interfaces en [lib/data/repositories/repositories.dart](lib/data/repositories/repositories.dart). Hay **dos implementaciones completas**: en memoria/mock ([lib/data/mock/](lib/data/mock/)) y **real contra Supabase** (Auth en [lib/data/supabase/supabase_auth_repository.dart](lib/data/supabase/supabase_auth_repository.dart); los 7 repos de datos en [lib/data/supabase/supabase_data_repositories.dart](lib/data/supabase/supabase_data_repositories.dart)). El selector está en [lib/providers/repository_providers.dart](lib/providers/repository_providers.dart): según `AppConfig.useSupabase` (`--dart-define=USE_SUPABASE=true`) se usa una u otra **sin tocar UI ni lógica**. Por defecto = mock.
- **WhatsApp:** compartir vía links `wa.me` con `url_launcher` — helper en [lib/core/whatsapp.dart](lib/core/whatsapp.dart) (incluye la leyenda de marketing al pie). No usar email.
- **PDF:** `pdf` + `printing` integrados. Servicio en [lib/core/pdf/pdf_service.dart](lib/core/pdf/pdf_service.dart) (recibo y reporte; compartir/imprimir; branding al pie). Usa la fuente **Plus Jakarta Sans** embebida (`assets/fonts/`, cargada como tema del PDF), por lo que el pie del recibo ya usa la raya real "—" (U+2014).
- **Tipografía:** Plus Jakarta Sans empaquetada en `assets/fonts/` (subset latino estático 400/500/600/700), aplicada como `fontFamily` del tema ([lib/core/theme/app_theme.dart](lib/core/theme/app_theme.dart)) y en el PDF.
- **Foto de perfil:** `image_picker` (galería) → sube a Supabase Storage (bucket `avatars`, público, RLS por carpeta = `user_id`); URL pública en `users.photo_url`. Métodos `uploadAvatar`/`updateProfile`/`setActiveCommittee` en `AuthRepository`. En mock es decorativa.
- **Offline-first:** `hive`/`hive_flutter` (caché) + `connectivity_plus`. Capa en [lib/data/offline/offline_repositories.dart](lib/data/offline/offline_repositories.dart) + almacén en [lib/data/local/](lib/data/local/). Los repos Supabase se envuelven en decoradores: LECTURA = red primero (timeout 10s) con fallback a caché; ESCRITURA = directo si hay red, o optimista en caché + cola de sync si no. `SyncRunner` reproduce la cola al recuperar señal/al arrancar. Solo encola ante errores de RED (`isOfflineError`), no de servidor. Se activa junto con Supabase (`offlineInfraProvider` lo inyecta `main()`); en mock no hay caché. Indicador de pendientes en el dashboard (`syncRunnerProvider.pendingCount`).
- **Desbloqueo rápido:** `local_auth` (huella) + `flutter_secure_storage` (PIN de 4 dígitos hasheado con `crypto`). Servicio en [lib/core/security/local_auth_service.dart](lib/core/security/local_auth_service.dart); estado en `lockProvider`; pantallas [lib/features/auth/lock_screen.dart](lib/features/auth/lock_screen.dart) y `security_screen.dart`. El gate vive en el router (`Routes.lock`); el candado se evalúa al arrancar (splash) y se re-arma al pasar a segundo plano ([app.dart](lib/app.dart) observa el ciclo de vida). Es una capa SOBRE la sesión (no la reemplaza); el logout limpia el PIN. Requiere `MainActivity : FlutterFragmentActivity` y permiso `USE_BIOMETRIC`.

## Backend Supabase

Proyecto creado y conectado por MCP. URL `https://nwgehorqgqshcgrjlogo.supabase.co`; **publishable key** (cliente, segura) `sb_publishable_wzjseVaCz0fjy5UkAT8Fkw_Vgl8XJc4` (úsala vía `--dart-define`/config, no la hardcodees; ya es el default de [lib/core/app_config.dart](lib/core/app_config.dart)). El **esquema completo está aplicado** (migraciones 001-010): 10 tablas del análisis §3 + 9 ENUMs, con **RLS activado y con políticas** (migr. 006-008): helpers `is_committee_admin`/`is_committee_member`/`is_super_user` (SECURITY DEFINER) y políticas por comité; un trigger `on_auth_user_created` crea la fila de `public.users` al registrarse. Migr. 009 añadió la columna `tariff_history.reason` y el trigger `trg_receipt_acknowledged` que notifica al tesorero cuando un vecino da acuse (un vecino no puede insertar notificaciones de otro usuario, por eso es server-side). Migr. 010 endurece el grant de esa función de trigger.

**IDs UUID v4 generados en el cliente** ([lib/core/ids.dart](lib/core/ids.dart) `newId()`): las PKs en Postgres son `uuid`, y un id estable desde la creación (aún offline) es la base correcta para offline-first. Usar `newId()` al crear entidades, nunca `'c-${timestamp}'`.

**Decisión de auth (confirmada 2026-06-26):** **Supabase Auth con correo + contraseña** como identidad (emite JWT real → RLS directo con `auth.uid()`, sin Edge Function). Encima, **desbloqueo rápido con huella o PIN** local (`local_auth` + `flutter_secure_storage` — pendiente). SMS se podrá agregar después como provider de teléfono. Correos transaccionales saldrán de dominio propio vía SMTP custom cuando exista `aguaadmin.mx`. Se descartó el PIN-custom-vía-Edge-Function por más complejo. **Auth y los 7 repos de datos ya tienen implementación Supabase** detrás de `AppConfig.useSupabase`; verificado end-to-end bajo RLS por SQL (simulando `auth.uid()`), **pendiente probar el flujo completo en dispositivo** antes de activar `USE_SUPABASE=true` por defecto. Por defecto la app sigue en mock.

## Estructura de `lib/`

```
lib/
├── main.dart                      # entrypoint: ProviderScope + AguaAdminApp
├── app.dart                       # MaterialApp.router + tema claro/oscuro (themeMode.system)
├── core/
│   ├── app_info.dart              # NOMBRE de la app y marca centralizados (ajustable; nombre PENDIENTE)
│   ├── whatsapp.dart              # links wa.me + leyenda de marketing
│   ├── theme/app_theme.dart       # tema claro+oscuro desde tokens de Stitch (teal, verde WhatsApp, 55+)
│   └── router/app_router.dart     # rutas por rol + auth (bienvenida/entrar/crear-cuenta) + redirect
├── models/                        # entidades inmutables + fromJson/toJson (sin codegen)
│   ├── enums.dart                 # UserRole, SubscriptionTier, etc. (value = ENUM Postgres)
│   ├── app_user.dart, committee.dart, member.dart, payment.dart
│   ├── receipt.dart               # recibo: admin emisor, descripción, detalles, sentAt, acuse
│   ├── announcement.dart          # aviso comunitario (tesorero/vocal → dashboard vecino)
│   └── app_notification.dart      # notificación + NotificationType (acuse, tarifa, etc.)
├── data/
│   ├── repositories/repositories.dart   # interfaces (Auth/Committee/Member/Payment/Receipt/Announcement/Notification)
│   └── mock/                            # MockStore (seed) + InMemory*Repository
├── providers/                     # Riverpod: repository_providers, session_providers,
│                                  #   data_providers (members/payments), payment_actions
└── features/                      # una carpeta por rol/área; cada rol tiene su *_shell
    ├── onboarding/ (bienvenida), auth/ (login + register), common/ (splash, placeholder)
    ├── admin/ (tesorero: dashboard, vecinos, detalle, registrar pago, recibo, perfil — reales), vocal/, member/, super_user/
```

Convenciones: modelos sin code-generation (mapeo JSON manual, deliberado para mantener pocas dependencias). Las claves JSON usan los nombres de columna de Postgres (snake_case) del esquema del análisis §3. Cada rol tiene un `*_shell` con su `NavigationBar` interno (Inicio·Vecinos·Reportes·Perfil en admin); las pantallas aún sin construir usan `PlaceholderScreen`. **El nombre de la app es provisional** y vive solo en `lib/core/app_info.dart` — cámbialo ahí. El logo (ajolote) está en `assets/branding/ajolotec.png` y como ícono de launcher (regenerar con `dart run flutter_launcher_icons`). Diseños fuente en `Stitch/` (modo diurno y oscuro) — úsalos como referencia visual al construir pantallas.

## Estado actual vs. arquitectura planeada (IMPORTANTE)

La base arquitectónica está montada: **todas las entidades del dominio modeladas** con repos mock y providers; router por rol; tema. La lógica clave vive en modelos/repos: acuse de recibo (`Receipt.acknowledge` → notifica al admin emisor), anulación con audit trail (`Payment.cancel`), etiqueta de morosos (`Member.debtLabel`).

**Ya implementado (real, sobre mocks)** — el flujo completo del MVP sobre repos en memoria:
- **Tesorero:** dashboard (cobrado/al corriente/deben), **Vecinos** (PAGADOS|MOROSOS + búsqueda + **agregar vecino**), **detalle del vecino** con historial, **registrar pago en ~10s** ([payment_actions.dart](lib/providers/payment_actions.dart)) → recibo + baja de adeudo + **compartir por WhatsApp** + **PDF (compartir/imprimir)**; **gastos** (CRUD), **reportes para asamblea** con **export PDF**, **tarifa con historial** (audit trail `tariff_change`/`tariff_history`), **datos del comité** y **mis datos** editables, **crear comité** (guard de onboarding en AdminShell + "crear otro comité" multi-tenant), **notificaciones de acuse** (campana con badge).
- **Vocal/Vecino/Super usuario:** shells reales. Vecino: estado + "Mis pagos" con recibo y **acuse recibido**. Super usuario: panel global + **comités** + **auditoría** de pagos.

**Conexión a Supabase: HECHA (2026-06-27).** Auth + los 7 repos de datos tienen impl Supabase detrás de `AppConfig.useSupabase`; verificado end-to-end bajo RLS por SQL y **en dispositivo** (login real OK). Requirió: permiso INTERNET en el `AndroidManifest` (en release NO se agrega solo), y desactivar "Confirm email" en el panel para registro fluido (el registro ya maneja el caso de confirmación pendiente con `EmailConfirmationRequired`). El comité activo y el perfil se **persisten** en `public.users`.

**También HECHO (2026-06-27):** anular pago desde la UI (detalle del vecino → menú → motivo; reintegra adeudo, audit trail); foto de perfil real (image_picker + bucket `avatars`); fuente Plus Jakarta Sans (UI + PDF con "—" real).

**Actualización en vivo con la app ABIERTA: HECHO (2026-06-28) — sin Firebase.** Bug arreglado: el badge rojo de anomalías (y campana/avisos) solo se refrescaba al reiniciar la app, porque todos son `FutureProvider` one-shot kept-alive en el AppBar (no había stream ni polling). Solución en 3 capas: (1) **Supabase Realtime** ([lib/providers/realtime_providers.dart](lib/providers/realtime_providers.dart) `realtimeWatcherProvider`, observado por los 3 shells) — suscripción websocket a `notifications` (por `user_id`), `anomaly_reports`/`announcements`/`payments` (por `committee_id`) que invalida los providers al instante; no-op en mock; (2) **refresco al volver del segundo plano** ([app.dart](lib/app.dart) `resumed` → invalida campana/anomalías/avisos/vecinos/pagos), respaldo para offline; (3) **deslizar para refrescar** en el inicio del tesorero. Migr. 022 agrega esas 4 tablas a la publicación `supabase_realtime` (RLS sigue aplicando por suscriptor). **Push con app CERRADA sigue pendiente (requiere FCM/Firebase, ver más abajo y [docs/PUSH_FCM.md](docs/PUSH_FCM.md)).** Falta verificar en dispositivo.

**Offline-first: HECHO (2026-06-27, v1).** Caché de lectura para todas las consultas + cola de escritura (registrar/anular pago, alta/edición vecino, gastos, avisos, acuse, marcar leído). Verificado con 5 tests (caché, cola, replay). **Falta verificar en dispositivo** (modo avión) y, a futuro, resolución de conflictos más fina. La config del comité (crear/editar/tarifa) y el perfil/avatar siguen siendo online-only (no se encolan; muestran error si no hay red).

**Desbloqueo huella/PIN + notificaciones del vecino: HECHO (2026-06-27).** Falta verificar la biometría/PIN en dispositivo (no se prueba en emulador/CI). **Avisos del vocal** ya funcionaban (crea avisos vía `AnnouncementsScreen`).

**Avisos→notificaciones, acuses de lectura y reporte de anomalías: HECHO (2026-06-27).** Migración 012: `notifications.committee_id` + trigger `trg_new_announcement` (al publicar un aviso, notifica a todos los usuarios ligados al comité menos al creador) + política RLS `notifications_committee_staff_read` (tesorero/vocal leen las notifs de su comité). Pantalla "Quién lo vio" ([announcements_screen.dart](lib/features/admin/announcements_screen.dart) `AnnouncementReadsScreen`, `announcementReadsProvider`, `NotificationRepository.announcementReads`). **Reporte de anomalías** del vecino vía WhatsApp ([report_anomaly_screen.dart](lib/features/member/report_anomaly_screen.dart), botón en su inicio) al contacto de emergencia del comité. PDF del recibo: referencia acortada (UUID→8 chars) y `_row` con `Expanded` (ya no se desborda). Recibo del vecino: indicador claro de acuse. **Nota:** el fan-out solo llega a vecinos CON cuenta de usuario; hoy "agregar vecino" no crea cuenta, así que en un demo de un solo usuario no se ve (falta flujo de invitación/alta de vecino como usuario).

**Alta de vecinos con/sin cuenta + autovinculación: HECHO (2026-06-28).** Nombre de la app = **"El Agua"** (app_info + AndroidManifest label + dominio `elagua.tolotec.com`). El padrón (`committee_members`) es la fuente de verdad; la cuenta es un enganche opcional. [add_member_screen.dart](lib/features/admin/add_member_screen.dart): switch "Crear perfil de app"; SIN cuenta = dirección obligatoria, correo/teléfono opcionales; CON cuenta = nombre/correo/teléfono/dirección obligatorios → llama Edge Function `invite-member` (createUser rol member, email_confirm, vía service key; devuelve contraseña temporal) → ficha PDF ([PdfService.buildAccountCard]) por WhatsApp (FUNCIONA YA). El **correo** lo intenta la función vía denomailer SOLO si están sus secretos SMTP (`SMTP_HOST/PORT/USER/PASS/FROM`); falta `supabase secrets set` con las creds de noreply@elagua.tolotec.com. Nota: `createUser` no dispara el correo de Supabase Auth; por eso el envío es propio. **Autovinculación** (migr. 013/016, trigger `handle_new_user`): al registrarse un correo que coincide con una ficha sin cuenta, se engancha (user_id) y el usuario queda rol member + active committee, conservando historial. Un "sin cuenta" se puede vincular después agregándole correo e invitándolo. Preparado para match por teléfono a futuro. **Reporte de anomalías** ahora NO va por WhatsApp: crea fila en `anomaly_reports` (migr. 015) → trigger notifica a tesorero/vocal (tipo `anomaly_reported`) → badge ROJO de pendientes en admin/vocal shell → [anomalies_screen.dart](lib/features/admin/anomalies_screen.dart) lista→detalle→"Contactar por WhatsApp"+"Marcar como atendida". **Avisos:** botón "Marcar como visto" del vecino. **Recibos:** "Expedido por: [Rol] [Nombre]".

**Pre-release (2026-06-28):** notificaciones para TODOS los eventos (triggers 026: pago registrado/anulado→vecino, anomalía atendida→vecino, aviso leído→tesorero, tarifa→vecinos; enum 025 con `payment_cancelled`/`anomaly_attended`/`announcement_read`); push en primer plano con `flutter_local_notifications` (canal `el_agua_default`, ícono silueta blanca del ajolote en `res/drawable-*/ic_stat_notification.png`, color teal); **recuperar contraseña con código de 6 dígitos** dentro de la app ([forgot_password_screen.dart](lib/features/auth/forgot_password_screen.dart), ruta `Routes.forgotPassword`, botón en login; `AuthRepository.sendPasswordResetCode`/`resetPasswordWithCode` con `verifyOTP`+`updateUser`; plantilla de correo de recuperación cambiada a OTP vía Management API, `mailer_otp_length=6`). Correo transaccional: **Resend** como SMTP de Supabase (remitente `noreply@send.elagua.tolotec.com`), resolvió la entregabilidad que Titan no lograba.

**Push de Android con app cerrada (FCM): IMPLEMENTADO y verificado end-to-end del lado servidor (2026-06-28). Secretos `FCM_SERVICE_ACCOUNT` y `PUSH_HOOK_SECRET` ya configurados; falta solo la prueba en dispositivo real.** Proyecto Firebase `el-agua-f7c09`; `applicationId = el.agua.android` (cambiado desde `com.example.aguaadmin` para coincidir con Firebase). App: `firebase_core`+`firebase_messaging`, init en [main.dart](lib/main.dart) (solo con `USE_SUPABASE`), [lib/core/push/push_service.dart](lib/core/push/push_service.dart) guarda el token en `device_tokens` y lo da de baja al cerrar sesión (enganchado al ciclo de sesión en [app.dart](lib/app.dart)). Servidor: Edge Function **`send-push`** (FCM HTTP v1, firma JWT con service account vía Web Crypto; verify_jwt=false, auth por header `x-push-secret`) + `pg_net` (migr. 023) + trigger `trg_notify_push` en `INSERT` de `notifications` (migr. 024, lee `push_hook_secret` del Vault). **Falta (manual):** poner los secretos `FCM_SERVICE_ACCOUNT` y `PUSH_HOOK_SECRET` en la Edge Function (sin ellos `send-push` es no-op seguro) y verificar en dispositivo real. Detalle en [docs/PUSH_FCM.md](docs/PUSH_FCM.md). El service account JSON NO va al repo (`.gitignore`). Las notificaciones in-app (campana) y el realtime con app abierta siguen funcionando por su cuenta.

**PRIVACIDAD/RLS del vecino: HECHO.** Las políticas SELECT de `payments`/`receipts` restringen al vecino a solo sus propias filas (subconsulta por `member_id` ligado a `auth.uid()`), y `committee_members` a su propia ficha (`user_id = auth.uid()`); el staff/super sigue viendo todo su comité. Un vecino con cuenta ya NO puede leer datos de otros vecinos vía API.

**Rendimiento de RLS/índices (Supabase best practices): HECHO (2026-07-01).** Auditoría contra los advisors de Supabase (skill `supabase-postgres-best-practices`). Se aplicaron dos migraciones: **`p3_covering_indexes_for_foreign_keys`** (24 índices para llaves foráneas sin cobertura) y **`p1_p2_rls_perf_optimize_policies`** (reescritura de las 34 políticas RLS). Correcciones: (P1) envolver `auth.uid()`/`is_super_user()`/`ine_approved()` en `(select …)` para que se evalúen una vez por consulta y no por fila → `auth_rls_initplan` 18→0; (P2) fusionar/separar políticas permisivas solapadas (una `ALL` + una `SELECT` en la misma tabla se convertían en 2 evaluaciones por SELECT; ahora las de escritura se dividen en INSERT/UPDATE/DELETE cuando coexiste un SELECT más amplio, o se fusionan en un solo `ALL` cuando comparten condición) → `multiple_permissive_policies` 77→0; y apuntar todas las políticas al rol `authenticated` en vez de `public` (excepto `legal_documents` SELECT, que sigue abierto a `anon` para pantallas pre-login). El advisor de performance queda limpio salvo `unused_index` (INFO) sobre los índices nuevos —esperado con datos de prueba; NO borrarlos, sirven para escala. Verificado con `get_advisors`.

**Escalabilidad de RLS (P5) — HECHO y validado con prueba de carga (2026-07-01).** Migr. `p5_setbased_rls_helpers_for_scale`. Una prueba de carga (comité sintético desechable de **5 000 vecinos / 50 000 pagos**, medido con `EXPLAIN ANALYZE` bajo RLS real via `set local role authenticated` + `request.jwt.claims`) reveló que P1-P3 NO bastaban: el patrón `is_committee_staff(committee_id)` (helper `SECURITY DEFINER` con argumento de COLUMNA) se evalúa **por fila**, causando *seq scans* de 6 s (tesorero ve pagos del comité) y 14 s (vecino), y 632 ms en el padrón. Fix: helpers **sin argumento de fila** que devuelven el CONJUNTO de comités/miembros del usuario — `public.my_staff_committees()` y `public.my_member_ids()` (`setof uuid`, `stable security definer`) — usados en las políticas SELECT de `payments`/`receipts`/`committee_members` como `committee_id in (select public.my_staff_committees())` / `member_id in (select public.my_member_ids())`. Al no depender de la fila, el planner los evalúa **una vez** (`hashed SubPlan`) y hace *hash semi-join*. Resultado medido: pagos del comité 6090→**24 ms** (~256×), pagos del vecino 13862→**13 ms** (~1090×), padrón 632→**6 ms** (~110×); seguridad preservada (el vecino sigue viendo solo lo suyo). Siguen siendo `SECURITY DEFINER` para evitar recursión de RLS; `EXECUTE` revocado a `anon`/`public`, concedido a `authenticated`. Nota: las políticas de ESCRITURA (INSERT/UPDATE/DELETE) siguen usando `is_committee_*(committee_id)` porque operan sobre 1 fila (costo por fila irrelevante); solo se migraron los SELECT de tablas grandes. Datos sintéticos eliminados tras la prueba (migr. `loadtest_*`). **Endurecimiento de seguridad (P4): parcialmente HECHO.** Migr. `p4_revoke_anon_execute_on_rls_helpers`: revocado `EXECUTE` a `anon`/`PUBLIC` de los 4 helpers internos de RLS (`is_committee_admin`/`is_committee_member`/`is_committee_staff`/`is_super_user`) — `authenticated` conserva el grant (lo necesita RLS), la app no se afecta; cerró las 4 alertas `anon_security_definer_function_executable`. **Quedan por diseño / manuales:** las 8 alertas `authenticated_security_definer_function_executable` NO son accionables (esos helpers deben ser ejecutables por `authenticated` para RLS, y `committee_staff`/`discover_committees`/`leave_committee`/`ine_approved` son RPCs que la app llama autenticada); **mover `pg_net` fuera de `public`** se omitió por riesgo (el trigger `trg_notify_push` depende de la extensión — hacerlo con cuidado y reprobar el push); **activar "Leaked Password Protection"** en el dashboard de Auth (Authentication → Passwords), un clic, sin riesgo de build.

**Derechos ARCO / privacidad del titular (LFPDPPP): HECHO (2026-07-03).** Requisito para el primer release real (además lo exige Google Play). Tres capacidades desde el perfil de todos los roles ([lib/features/common/account_management_section.dart](lib/features/common/account_management_section.dart), inyectado en `ProfileScreen` del tesorero y `RoleProfileScreen` de vocal/vecino/super):
- **Cancelación (eliminar mi cuenta):** Edge Function `delete-account` (verify_jwt, service key). **Estrategia = anonimización en sitio**, NO hard-delete: el audit trail inmutable (payments/receipts/expenses/tariff_history con FK `RESTRICT` a `users`) impide borrar la fila; la ley permite cumplir la cancelación por bloqueo/disociación cuando hay deber de conservación contable. La función: (1) **bloquea** si el usuario es admin de un comité (`AccountOwnsCommitteeException` → debe transferir/eliminar el comité primero, evita orfandad); (2) desvincula sus fichas del padrón (`committee_members.user_id → null`, se conservan como registro del comité); (3) anula refs nulleables (`anomaly_reports.created_by`); (4) borra datos de cuenta sin valor de auditoría (device_tokens, notifications, join_requests); (5) borra objetos de Storage (avatar + INE); (6) anonimiza `public.users` (name='Cuenta eliminada', email/phone/photo/pin/ine→null, `deleted_at=now()`, migr. `account_deletion_add_deleted_at`); (7) deshabilita el login vía `auth.admin.updateUserById` (baneo largo + scrub del correo, liberándolo para re-registro). La UI pide escribir "ELIMINAR" y al terminar limpia sesión/PIN (`SessionNotifier.deleteAccount`).
- **Acceso/portabilidad (descargar mis datos):** `AuthRepository.exportMyData()` lee solo las filas del titular (RLS) — perfil, membresías, pagos, recibos, consentimientos — y `PdfService.buildDataExport()` arma un PDF; marca `users.data_exported_at`.
- **Acceso al aviso en todo momento:** enlace "Aviso de privacidad y términos" (`LegalDocsListScreen`) que reusa `LegalDocViewerScreen`, ya no solo visible en el registro.

**Minimización de INE: HECHO (2026-07-03).** Las imágenes ya se comprimen al subir ([image_util.dart](lib/core/image_util.dart) `compressDocument`: 1280px, JPEG 80% — legible y ligero; eso es rendimiento, no privacidad). Decisión de retención: al **RECHAZAR** una INE, `reviewIne` (impl Supabase) **borra los objetos de Storage y anula las rutas** (no se conserva un documento no validado; el usuario resube al reintentar); al **APROBAR se conservan** como evidencia de qué identidad se validó (defensa ante un reclamo legal). El super puede borrar del bucket `ine` por la política de Storage `ine_owner_delete` (`is_super_user()`). En mock la INE es decorativa (sin Storage), no refleja el borrado.

**Aún pendiente (para la app final, no mock):** el `contract` v2 debería declarar responsable(comité)/encargado(app) para el padrón capturado por el tesorero; push Android (FCM, ver arriba); descargar reporte de quién lee las notificaciones (la data ya existe vía `announcementReads`); para que el correo de invitación funcione 100%, secretos SMTP en la Edge Function si se quisiera correo custom (hoy usa el correo de Supabase Auth); verificación en dispositivo de biometría/offline/alta-de-vecino; afinar resolución de conflictos del sync offline. Nota offline/RLS: registrar pago en Supabase pone `synced_at=now`; la actualización de adeudo del vecino requiere rol admin (un vocal registrando pago fallaría ese update bajo RLS — revisar al pulir el rol vocal). No asumas que un flujo usa backend real solo porque la pantalla existe. Sigue el timeline del [análisis](ANALISIS_ARQUITECTURA_MVP.md) §8.

## Comandos

No es un repo git todavía. Flutter 3.44.x / Dart 3.12.2.

**El SDK de Flutter NO está en el PATH.** Está en `C:\src\flutter`. En PowerShell antepón:
```powershell
$env:Path = "C:\src\flutter\bin;$env:Path"
```

```bash
flutter pub get                 # instalar dependencias (tras editar pubspec.yaml)
flutter run                     # correr en dispositivo/emulador conectado
flutter run -d chrome           # correr como web PWA
flutter analyze                 # lint + análisis estático (usa flutter_lints)
flutter test                    # correr todos los tests
flutter test test/app_test.dart # correr un solo archivo de test
flutter build apk               # build Android (target principal)
```

Tests con `flutter test`. Hay duplicación: [test/app_test.dart](test/app_test.dart) y [test/widget_test.dart](test/widget_test.dart) contienen el mismo test — consolida en uno al tocarlos.

## Restricciones de producto que guían cada decisión técnica

Estas no son obvias desde el código y son la razón de ser del producto:

- **La app no maneja dinero.** Solo registra pagos en efectivo/transferencia que el tesorero ya cobró. No integrar pasarela de pagos en v1.
- **WhatsApp, no email.** Todo flujo de notificación/compartir va por WhatsApp vía links `wa.me` con mensaje prearmado. No construir flujos que dependan de email.
- **Offline-first.** Las pantallas de consulta (lista de vecinos, quién debe) y el registro de pagos deben funcionar **sin conexión**; sync automático al recuperar señal. Diseñado para Android gama media-baja de 3-4 años con 3G inestable.
- **Auth por PIN de 4 dígitos** (hasheado), no OAuth/Google/Facebook. Foto de perfil obligatoria en onboarding.
- **Lenguaje 100% humano en español mexicano.** En la UI nunca usar tecnicismos ("módulo", "dashboard", "sincronización", "padrón"). Usar "tus vecinos", "quién debe", "estado de cuenta", "reportes para la asamblea". Solo español.
- **Accesibilidad para 55+ años:** texto y botones grandes; ninguna tarea principal debe requerir más de 3 toques (registrar pago en ~10 segundos).
- **El recibo es marketing:** cada recibo PDF generado debe llevar el branding de AguaAdmin al pie ("Recibo generado con AguaAdmin — aguaadmin.mx").
- **Audit trail inmutable:** los pagos no se borran, solo se "anulan con nota" (`is_cancelled` + motivo + quién). Cambios de tarifa se registran en `tariff_history`.
- **Color primario** azul marino / verde agua (el código actual usa `Color(0xFF0F766E)`). Nada de neón ni gradientes complejos.

Anti-features de v1 (ver brief §"Lo que NO debe tener"): cobro en línea, chat entre vecinos, login social, multi-idioma, votaciones. No los implementes aunque parezcan útiles.

## Roles

Cuatro roles con permisos distintos — el control de acceso es central (RLS en Supabase + chequeos en `role_service`):
- **Tesorero/Admin** — dueño de **UN** comité (relación 1:1, migr 043: `unique(committees.admin_id)`). Puede editarlo pero **no crear otro ni eliminarlo** (solo el super borra). "Crear comité" solo aparece en el onboarding (cuando aún no tiene comité).
- **Vocal** — registra pagos y ve avisos; NO ve reportes financieros ni gestión; **no modifica datos del comité**. Pertenece a un solo comité.
- **Vecino** — su cuenta, pagos y avisos; "acuse recibido" en recibos. **Sí puede seguir varios comités** (propiedades en distintas localidades) — el 1:1 es solo para el staff.
- **Super Usuario (José)** — acceso global de auditoría (`is_super_user`); único que puede borrar comités y editar cualquiera.
