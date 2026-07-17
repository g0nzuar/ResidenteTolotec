# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Qué es esto

**Inquilino Tolotec** es una app Flutter (Android primero, luego iOS y Web PWA) para **administradores de inmuebles en México**, en dos variantes de uso (`Committee.propertyKind`, ver Iteración 2026-07-17 más abajo): **caseros/arrendadores** con varias propiedades en renta (cuartos, departamentos, casas, locales) y **administradores de residenciales** que cobran cuota de mantenimiento a sus vecinos. El cliente que paga y decide es el **Administrador**, no el habitante/vecino. La app **registra y reporta pagos; nunca toca dinero** (no es pasarela de pagos) — decisión de producto fija.

**Origen del código:** es una adaptación de **AguaAdmin/"El Agua"** (app para tesoreros de comités de agua). El codebase completo de El Agua funciona aquí tal cual; la adaptación al dominio de rentas está EN CURSO (ver "Plan de adaptación"). Documentos fuente:
- [InquilinoTolotec_Brief.md](InquilinoTolotec_Brief.md) — brief del producto NUEVO (rentas): roles, modelo de dominio, features nuevas, anti-features. **Léelo antes de implementar features de producto.**
- [RESUMEN_EJECUTIVO.md](RESUMEN_EJECUTIVO.md) y [ANALISIS_ARQUITECTURA_MVP.md](ANALISIS_ARQUITECTURA_MVP.md) — documentos **LEGADO** de AguaAdmin. Siguen siendo la mejor referencia del esquema SQL, servicios y flujos que el código implementa hoy; léelos con el glosario de abajo en mente.
- [FUNCIONALIDADES_POR_ROL.md](FUNCIONALIDADES_POR_ROL.md) — inventario del estado REAL del código: todo lo que hace la app hoy, clasificado por rol (Administrador/Auxiliar/Residente/Superadmin) + transversales. Consúltalo para saber qué ya existe antes de implementar; actualízalo al agregar/quitar features de UI.

## Glosario de dominio (CRÍTICO)

**Decisión:** los identificadores internos (clases Dart, tablas, enums de BD, rutas de repos) CONSERVAN los nombres de AguaAdmin para no reescribir repos, RLS, triggers y Edge Functions. Solo se renombra lo que ve el usuario (labels, textos de UI, `UserRole.label`). Mapeo:

| Código/BD (NO renombrar) | Producto (UI) |
|---|---|
| `Committee` / `committees` / "comité" | **Inmueble** |
| `Member` / `committee_members` / "vecino" | **Residente** (antes "Habitante", renombrado 2026-07-09) |
| `UserRole.admin` ("Tesorero") | **Administrador** |
| `UserRole.vocal` ("Vocal") | **Auxiliar** |
| `UserRole.member` ("Vecino") | **Residente** |
| `is_super_user` ("Super usuario") | **Superadmin** |
| anomalías / `anomaly_reports` | **Desperfectos** |
| tarifa / `tariff_*` | **Cuota de renta** (ahora por habitante) |

## ⚠️ PELIGRO: producción de El Agua vive en la MISMA cuenta de Supabase

El backend propio ya está activo: la app y [.mcp.json](.mcp.json) apuntan a **Supabase `rlrgrorwhekbyvhcbrbw`** (migrado 2026-07-04, ver plan de fases) y a **Firebase `inquilino-tolotec`**. PERO el proyecto de PRODUCCIÓN de El Agua (`nwgehorqgqshcgrjlogo`) está en la misma cuenta/organización de Supabase y es visible desde los mismos conectores: **jamás corras DDL, deletes ni deploys contra ese ref**; verifica el `project_id` en cada operación de MCP.

## Decisiones de producto confirmadas (2026-07-04)

- **Relaciones:** 1 Administrador : N Inmuebles (eliminar el 1:1 de la migr. 043 de El Agua). 1 Inmueble : N Habitantes. 1 cuenta de habitante : **1 inmueble** (restringir la multi-membresía del vecino). 1 Auxiliar : 1 inmueble (como hoy).
- **Cuota por habitante** (ya no por inmueble): monto + periodicidad (**Diaria, Semanal, Quincenal, Mensual, Bimestral, Semestral, Anual**) + día/fecha de pago fijados al alta (el sistema calcula vencimientos) + **fecha de fin opcional** (fin de contrato → dejan de generarse recordatorios; marcar inactivo también detiene). Cambios de cuota → historial + notificación al habitante (reusar el patrón `tariff_history`).
- **Recordatorios de vencimiento:** notificación (push + campana) a Administrador **y** Habitante. "Recordar X días antes" = **global por administrador** (un valor, default 3). Periodicidad Diaria: sin "X días antes", aviso **el mismo día**.
- **Contrato firmado:** el Administrador sube 1+ **imágenes** por habitante a storage privado (patrón análogo a INE: compresión con `compressDocument`, URLs firmadas); el habitante **puede consultarlo**. No es firma electrónica.
- **Reportes:** gastos y percepciones agrupados por inmueble → balance por inmueble. El admin tiene listado "Mis inmuebles" + cambio de inmueble activo + crear inmueble (ya no solo en onboarding).
- **Habitante:** hereda todo lo del vecino; "buscar y seguir comités" queda **INACTIVA** (descubrimiento, join requests del lado habitante, unfollow). Entra solo por invitación/autovinculación por correo.
- **Se hereda TODA la funcionalidad de El Agua:** avisos con acuses de lectura, desperfectos, reuniones, INE + verificación de inmueble por Superadmin, recibos con acuse, anulación con motivo, offline-first, push FCM, realtime, huella/PIN, ARCO, recuperación de contraseña con código.
- **Negocio:** planes por número **total de habitantes** administrados (Free hasta 30; precios de pago por definir).
- **Branding:** nombre "Inquilino TOLOTEC" y dominio `inquilino.tolotec.com` ya están en [lib/core/app_info.dart](lib/core/app_info.dart) (única fuente del nombre). Logo oficial (ajolote abrazando una casita): `assets/branding/inquilino_tolotec.png` (fondo transparente, el que usa la UI vía `AppInfo.logoAsset`) e `inquilino_tolotec_icon.png` (fuente del ícono launcher/web, fondo negro; regenerar íconos con `dart run flutter_launcher_icons`). Solo el primero se empaqueta como asset; `ajolotec.png` quedó obsoleto.

## Plan de adaptación (fases)

**Fase 0 — Seguridad e identidad (primero):**
1. ~~Default `useSupabase=false` en `app_config.dart`~~ (hecho; ya volteado de regreso a `true` el 2026-07-04 con el backend nuevo migrado).
2. ~~`applicationId`/`namespace` → `inquilino.tolotec.android` en `android/app/build.gradle.kts`~~ (hecho; `MainActivity.kt` movido al paquete `inquilino.tolotec.android`).
3. ~~Renombrar labels de UI: `UserRole.label` (Administrador/Auxiliar/Habitante), textos de pantallas ("vecinos"→"habitantes", "comité"→"inmueble", "Tesorero"→"Administrador", "Vocal"→"Auxiliar", "anomalías"→"desperfectos", íconos de agua→casa), tagline en `app_info.dart` ("Las rentas de tus inmuebles, al día").~~ (hecho 2026-07-05, todos los roles/shells + PDF de recibos/reportes). Se eliminó `tariff_screen.dart`/`tariff_view_model.dart` (cuota a nivel comité, ya sin uso) y el alta de inmueble ya no pide "cuota del comité". Regenerar el ícono launcher solo si cambia el logo.

**Fase 1 — Backend nuevo:** (runbook detallado en [docs/SETUP_BACKEND.md](docs/SETUP_BACKEND.md). Las migraciones aplicadas (001–064) y el código fuente de las Edge Functions viven EN ESTE REPO: [supabase/migrations/](supabase/migrations/) y [supabase/functions/](supabase/functions/) — al cambiar el esquema, agrega la migración ahí además de aplicarla por MCP. Estado 2026-07-05: **réplica base + DELTAS de dominio COMPLETOS y verificados.** Base: 47 migraciones con los ajustes (043 saltada, 045 sin candado 1:1 y con drop de `committees_admin_write`, URL nueva en 024, marca en 033/034), 3 Edge Functions ACTIVE con marca nueva y canal `inquilino_default`, secreto `push_hook_secret` en Vault. Deltas (migr. 049–055): 7 periodicidades en `billing_frequency`, cuota por habitante, `reminder_days_before`, `contracts` + bucket, tipos `payment_due_*`, job pg_cron de recordatorios. Advisors: security solo con los WARN heredados (helpers `SECURITY DEFINER` + `pg_net` en public), performance solo INFO `unused_index` (base sin tráfico). La app apunta a este backend con `useSupabase=true`. Secretos `PUSH_HOOK_SECRET`/`FCM_SERVICE_ACCOUNT` de Edge Functions ✅ PUESTOS (verificado 2026-07-09 vía logs de `send-push`: 200 con ~400-600 ms = FCM real). Solo queda por confirmar §A.3 del runbook (ajustes de Auth del dashboard), migraciones ahora 001–072 — ver iteraciones de 2026-07-17 más abajo.)
1. ~~Crear proyecto Supabase y aplicar las migraciones extraídas~~ (hecho); ~~DELTAS de dominio (migr. 049–055)~~ (hecho 2026-07-05):
   - ~~`committees`: sin `unique(admin_id)`; la tarifa a nivel comité deja de usarse.~~ (base sin candado; `tariff_per_month`/`billing_frequency` del comité se conservan pero quedan sin uso).
   - ~~`committee_members`: + `billing_amount`, `billing_frequency` (7 periodicidades), `next_due_date`, `billing_end_date`. Único parcial en `user_id`.~~ (migr. 050; `handle_new_user` reescrita para autovincular UNA sola ficha y no romper el índice único).
   - ~~`users`: + `reminder_days_before` (int, default 3).~~ (migr. 051).
   - ~~Tabla `contracts` + bucket privado `contracts` con RLS (staff escribe; habitante dueño lee; carpeta = `member_id`).~~ (migr. 053; el candado "INE aprobada" de las escrituras se quitó después en la migr. 060).
   - ~~Recordatorios: job **pg_cron** diario (`payment-reminders-daily`, 14:00 UTC) que inserta `notifications` (`payment_due_soon`/`payment_due_today`) a habitante y admin según `next_due_date - reminder_days_before` (mismo día si diaria; nada tras `billing_end_date` o si inactivo; idempotente). Al registrar pago, trigger `trg_advance_next_due` recorre `next_due_date` (helper `add_billing_period`).~~ (migr. 055).
   - ~~ENUM `notification_type`: tipos nuevos `payment_due_*`; `trg_notify_push` los cubre solo.~~ (migr. 054).
   - Historial de cuota por habitante: `tariff_history` + `member_id` y `notify_tariff_changed` avisa solo al habitante afectado (migr. 052). **Pendiente en app (Fase 2):** actualizar el enum Dart `BillingFrequency` (hoy 3 valores) a las 7 periodicidades y mapear las columnas nuevas en modelos/repos.
2. ~~Crear proyecto Firebase (`inquilino-tolotec`), reemplazar `google-services.json`, desplegar las funciones~~ (hecho); ~~secretos `FCM_SERVICE_ACCOUNT` y `PUSH_HOOK_SECRET` en Edge Functions → Secrets~~ (hecho; verificado 2026-07-09 en los logs de `send-push`).
3. ~~Apuntar `.mcp.json` y los defaults de `app_config.dart` al proyecto nuevo con `useSupabase=true`~~ (hecho 2026-07-04).

**Fase 2 — Rol Administrador:** ✅ **HECHA 2026-07-05** (analyze limpio, 46 tests). Capa de datos de rentas (enum `BillingFrequency` a 7 valores + `rentalOptions`/`nextDate`; `Member` con cuota; `AppUser.reminderDaysBefore`; modelo `Contract`; `MemberRepository.changeBilling`/`billingHistory`; `ContractRepository`; `AuthRepository.updateReminderDays`; todo en mock+Supabase+offline). Pantallas: cuota en la ficha del habitante ([member_detail_screen.dart](lib/features/admin/member_detail_screen.dart) `_billingCard`/`_editBilling` + `billing_view_model.dart`); contrato ([member_contract_screen.dart](lib/features/admin/member_contract_screen.dart)); "Mis inmuebles" ([my_committees_screen.dart](lib/features/admin/my_committees_screen.dart) + conmutador en la barra del `AdminShell`); "recordar X días antes" ([reminder_settings_screen.dart](lib/features/admin/reminder_settings_screen.dart)); reportes = balance por inmueble ([reports_screen.dart](lib/features/admin/reports_screen.dart) + `committeeBalancesProvider`). Limpieza de Fase 0.3 ya aplicada: `tariff_screen.dart`/`tariff_view_model.dart` eliminados y el alta de inmueble sin "cuota del comité" (`tariffAmount` va en 0; queda `tariffHistoryProvider` sin uso, inofensivo).

**Fase 3 — Habitante y Auxiliar:** ✅ **HECHA 2026-07-05** (analyze limpio, 46 tests). Inicio del habitante ([member_shell.dart](lib/features/member/member_shell.dart)): tarjeta "Mi renta" (monto + periodicidad + **próximo vencimiento** + fin de contrato) y "Mi contrato" (reusa `MemberContractScreen` con `readOnly: true`); se quitó el botón "Buscar y seguir comités" (descubrimiento ya inalcanzable — `committee_discovery_screen.dart` quedó huérfano); "Reportar anomalía"→"Reportar desperfecto". Notificaciones: `NotificationType` + `payment_due_soon`/`payment_due_today` con icono y destino (habitante→su inicio; staff→habitantes) en [notifications_screen.dart](lib/features/admin/notifications_screen.dart). El Auxiliar (vocal) hereda todo sin cambios de código. **Pendiente (Fase 4, en dispositivo):** verificar el push de recordatorios con app cerrada en ambos roles.

**Fase 4 — Verificación en dispositivo y release:** flujo completo bajo el backend nuevo (login, offline/modo avión, biometría, push con app cerrada, recordatorios), textos revisados en lenguaje humano de rentas, listing de Play.

**Cambios posteriores a las fases (migr. 056–064, 2026-07-06/08):** backend + app ya implementados en mock+Supabase+offline:
- **Sin candado INE para operar** (migr. 060): se quitó `ine_approved()` de TODAS las escrituras de operación (heredado de El Agua, rompía el onboarding del admin recién registrado con errores de RLS). La frontera de seguridad que queda: identidad (`admin_id = auth.uid()`), membresía y verificación de inmueble por el Superadmin. Las políticas del bucket `ine` no cambian.
- **Habitaciones** (migr. 057): catálogo `rooms` por inmueble ([rooms_screen.dart](lib/features/admin/rooms_screen.dart), modelo [room.dart](lib/models/room.dart), `RoomRepository`); se asignan al habitante vía `committee_members.room_id` (`MemberRepository.assignRoom`); el habitante ve la suya.
- **Archivar inmueble** (migr. 058): el Administrador SÍ puede eliminar un inmueble: con habitantes o pagos se ARCHIVA (`committees.archived_at`, baja lógica que preserva el audit trail); vacío se borra de verdad (`CommitteeRepository.archive`/`delete`). "Mis inmuebles" oculta archivados.
- **Suspensión de administrador** (migr. 062–064): el Superadmin inhabilita/reactiva admins ([admins_screen.dart](lib/features/super_user/admins_screen.dart), `setUserSuspended`, `users.suspended_at`, tipos `account_suspended`/`account_reactivated`). Suspendido → TODO su mundo queda en SOLO LECTURA por RLS (admin, auxiliares y habitantes de sus inmuebles); la app muestra [read_only_banner.dart](lib/features/common/read_only_banner.dart). El estado se desnormaliza en `committees.frozen` (trigger lo sincroniza) porque auxiliar/habitante no pueden leer la fila `users` del admin. Es el mecanismo previsto para "fin de prueba gratuita".
- **Rebranding server-side** (migr. 056, 061): textos de los triggers de notificación en lenguaje de rentas ("comité"→"inmueble", "vecino"→"habitante", marca nueva); enums y lógica intactos.
- **Fix RLS de avatares** (migr. 059): el bucket `avatars` necesitaba política SELECT (limitada a la carpeta propia) para que el upsert del upload no fallara.

**Iteración "MejorasNavegacion" (2026-07-09, [MejorasNavegacion.txt](MejorasNavegacion.txt)):** analyze limpio, 53 tests.
- **Renombrado UI:** "Habitante"→"Residente" en toda la UI y nombre visible **"Residente TOLOTEC"** (`AppInfo.name` + label del launcher). SIN cambio: applicationId, dominio del recibo, paquete Dart e identificadores internos.
- **Navegación del admin:** barra superior solo desperfectos (ícono `build`) + campana; barra inferior Inicio · **Administrar** ([admin_manage_screen.dart](lib/features/admin/admin_manage_screen.dart): Mis inmuebles, Datos del inmueble, Habitaciones, Recordatorios, Solicitudes) · Perfil (queda Mis datos/Seguridad/cuenta). Dashboard: tarjetas navegables ("Cobrado este mes" → [collected_payments_screen.dart](lib/features/admin/collected_payments_screen.dart), ahora sí filtrado al mes actual; Deben/Al corriente → directorio filtrado) y cuadrícula Residentes · Reportes · Avisos y reuniones · Pagos y gastos.
- **Pantallas nuevas:** [residents_directory_screen.dart](lib/features/admin/residents_directory_screen.dart) (directorio GLOBAL multi-inmueble con filtros; provider `allMyMembersProvider`; abrir una ficha de otro inmueble cambia el activo primero), [announcements_meetings_screen.dart](lib/features/admin/announcements_meetings_screen.dart) (segmentos que embeben Avisos/Reuniones vía `embedded: true`), [payments_expenses_screen.dart](lib/features/admin/payments_expenses_screen.dart) (movimientos entró/salió/queda). Reportes con filtros de periodo y tipo.
- **Registrar pago** (migr. 065): `payments.concept` (texto libre) + `payments.is_one_off`. La periodicidad del formulario es editable y SOLO describe el cobro; "Pago único" (depósito/penalización) NO baja el adeudo (app) NI recorre `next_due_date` (el trigger `advance_next_due_date` lo ignora). El monto se prellena con la cuota DEL RESIDENTE (antes usaba la tarifa legada del inmueble); el VM es family por residente. Recibo `description` = concepto (default "Renta", ya no "Cuota de agua"); la notificación de pago incluye el concepto.
- **Fix 403 contratos** (migr. 066): en las políticas del bucket `contracts`, el `name` sin calificar de `storage.foldername(name)` dentro del `EXISTS` sobre `committee_members` resolvía a `cm.name` (columna de la tabla), no a la ruta del objeto → 403 en TODA operación desde la migr. 053. Recreadas con `objects.name` calificado. LECCIÓN: en políticas de storage con subqueries, SIEMPRE calificar `objects.name`.
- **Fix sesión perdida al reabrir:** `SupabaseAuthRepository.currentUser()` espera el primer evento de auth (restauración tardía), refresca el token vencido antes del select del perfil y, sin red, devuelve un perfil mínimo en vez de expulsar al usuario; `SessionNotifier.restore()` ya no puede dejar el splash colgado.
- **Fix layout:** tarjeta de habitación de la ficha del residente como fila propia (el `trailing` del ListTile apilaba el texto en vertical).

Pendientes heredados que siguen aplicando: resolución fina de conflictos del sync offline; secretos SMTP si se quiere correo custom en `invite-member`. RESUELTOS 2026-07-09: el update de adeudo por el vocal ya estaba cubierto (`members_staff_update` usa `is_committee_staff`, que incluye al vocal), pero `receipts_insert/update` seguían exigiendo admin → el vocal guardaba el pago y el recibo tronaba con 403; la **migr. 067** los abre a `is_committee_staff` (mismo candado de congelado; `receipts_delete` sigue admin-only; la rama del acuse del residente no cambia).

**Iteración "Armador de reportes + Residencial" (2026-07-17):** analyze limpio, 54 tests.
- **Branding:** logo del ajolote en el splash nativo Android (fondo blanco/negro según tema — `drawable/`, `drawable-night/`, `drawable-v21/launch_background.xml` + `drawable-nodpi/launch_logo.png`), en `web/manifest.json`/`web/index.html` (antes decían "aguaadmin") y en el encabezado de los 7 PDFs ([pdf_service.dart](lib/core/pdf/pdf_service.dart) `_brandHeaderCentered`/`_brandHeaderRow`, logo cacheado como `_theme()`).
- **Armador de reportes del administrador** ([reports_screen.dart](lib/features/admin/reports_screen.dart) reescrito, [report_builder_view_model.dart](lib/features/admin/view_models/report_builder_view_model.dart)): filtros combinables (inmueble(s) o todos, periodo con **rango personalizado**, tipo de cobro/pago único, forma de pago, residente, deudor/al corriente, categoría de gasto, habitación), vista previa en vivo, exporta **PDF o imagen** (`PdfService.buildCustomReport` + `ShareService.sharePdfAsImage`, ya existente). Providers nuevos multi-inmueble crudos: `allMyPaymentsProvider`/`allMyExpensesProvider` (antes solo existían agregados). Sin reportes guardados (decisión de producto).
- **Tipo de inmueble** (migr. 068, `committees.property_kind`: `'rental'|'residential'`): la app sirve tanto al **casero-inquilino** (Renta) como al **admin de residencial** (Cuotas de mantenimiento). `PropertyKind` en [enums.dart](lib/models/enums.dart) + [CommitteeVocab](lib/core/committee_vocab.dart) (helper de vocabulario: `fee`/`feeLower`/`resident`) consumido por las pantallas que hoy dicen "renta"/"inquilino" (inicio del residente, registrar pago, ficha del residente, armador de reportes). Selector al crear/editar inmueble. **Los identificadores de código/BD NO cambian** (sigue siendo `tariffAmount`, `billing_frequency`, etc.) — ver Glosario.
- **Transparencia financiera opcional** (migr. 068, `committees.share_finances`, solo ofrecido en inmuebles `residential`): el administrador puede activar que sus residentes vean cuánto se recaudó y en qué se gastó (nunca pagos individuales de otros — RLS: gastos se exponen fila por fila si `share_finances=true`; el recaudado solo como AGREGADO vía RPC `committee_finance_summary`, security definer). Tarjeta "Cómo se usa la cuota" en el inicio del residente ([member_shell.dart](lib/features/member/member_shell.dart) `_FinanceSummaryCard`), modelo [FinanceSummary](lib/models/finance_summary.dart), `financeSummaryProvider`.

**Iteración "Superadmin — mejoras de navegación" (2026-07-17, [MejorasNavegacion.txt](MejorasNavegacion.txt)):** analyze limpio, 54 tests.
- **Catálogos editables (Superadmin), migr. 069–070:** `PaymentMethod`/`ExpenseCategory` pasaron de ENUM fijo de Postgres/Dart a tablas (`payment_methods`, `expense_categories`) con `code` de texto como llave (preserva los valores existentes: `cash`/`transfer`/`check`, `chlorine`/etc.) — **"eliminar" = desactivar (`is_active`), nunca borrar de verdad**, para no romper el historial de pagos/gastos que ya usan ese `code`. Los modelos `Payment.method`/`Expense.category` pasaron de enum a `String` (el `code`). Nuevo `CatalogEntry` ([catalog_entry.dart](lib/models/catalog_entry.dart)), `CatalogRepository` (los únicos catálogos con decorador **offline**, a diferencia de `rooms`/`contracts`: alimentan el flujo offline-first de registrar pago/gasto). `failure_types` (migr. 070) es un catálogo simple y SIN FK (alimenta solo las sugerencias de "Reportar desperfecto"), así que ahí sí se borra de verdad. Pantalla [catalogs_screen.dart](lib/features/super_user/catalogs_screen.dart) (3 segmentos).
- **Reorganización de navegación del Superadmin:** 5 tabs → 4: **Global** ([global_screen.dart](lib/features/super_user/global_screen.dart), 3 segmentos embebidos: Administradores/Inmuebles/Residentes, con desglose por rol admin·auxiliar·residente — nuevo `staffCountsProvider`/`allMembersGlobalProvider`) · **Estado** ([status_screen.dart](lib/features/super_user/status_screen.dart): totales del sistema siempre visibles + segmentos Pagos/Bugs; se **omite** el uso de BD Supabase/Firebase por riesgo de exponer un token de Management API dentro del APK) · **Administrar** ([manage_screen.dart](lib/features/super_user/manage_screen.dart): Catálogos, Cuentas, Textos legales, Aviso de privacidad) · **Perfil**. `super_user_shell.dart` quedó solo con las pantallas compartidas (Cuentas/`EditUserScreen`, revisión INE, editor de textos legales).
- **Reporte de bugs** (migr. 071–072, `bug_reports` + bucket privado + trigger `notify_bug_reported`, reutiliza `notify_super_users()` ya existente): **cualquier rol** manda texto + captura opcional al Superadmin, sin acuse de vuelta. Botón "Reportar un error" en [account_management_section.dart](lib/features/common/account_management_section.dart) (un solo cambio, se propaga a los 4 roles). El Superadmin ve el **rol de quien reportó** (Administrador/Auxiliar/Residente/Superadmin) en Estado → Bugs ([bug_report_detail_screen.dart](lib/features/super_user/bug_report_detail_screen.dart)).
- **Lección de Riverpod:** `WidgetRef` **NO** tiene `.mounted` en `flutter_riverpod: ^2.6.1` (a diferencia de versiones más nuevas) — el guard correcto tras un `await` dentro de un `ConsumerWidget` es `context.mounted`, no `ref.mounted` (rompía con "Failed assertion" en diálogos que cierran con animación, ej. `catalogs_screen.dart`).
- Migraciones aplicadas y verificadas una por una contra `rlrgrorwhekbyvhcbrbw` vía la Management API de Supabase con un token temporal (no MCP — el conector no estaba autorizado en la sesión).

Pendientes: verificar en dispositivo el flujo completo de catálogos + reporte de bugs con backend real (ya instalado, falta recorrido manual); considerar si "Administrar catálogos" necesita reordenar (`sort_order`) por drag-and-drop en vez de solo agregar al final.

## Stack (heredado de El Agua — todo funcional)

- **State management: Riverpod** (`flutter_riverpod`). Providers en [lib/providers/](lib/providers/).
- **Routing: go_router** con redirección por rol — [lib/core/router/app_router.dart](lib/core/router/app_router.dart).
- **Capa de datos: patrón repositorio.** La UI depende SOLO de las interfaces en [lib/data/repositories/repositories.dart](lib/data/repositories/repositories.dart). Dos implementaciones completas: mock ([lib/data/mock/](lib/data/mock/)) y Supabase ([lib/data/supabase/](lib/data/supabase/)). Selector en [lib/providers/repository_providers.dart](lib/providers/repository_providers.dart) según `AppConfig.useSupabase` — se cambia de backend sin tocar UI ni lógica.
- **Offline-first:** `hive` + `connectivity_plus`. Decoradores en [lib/data/offline/offline_repositories.dart](lib/data/offline/offline_repositories.dart): LECTURA = red primero (timeout 10s) con fallback a caché; ESCRITURA = directa con red u optimista + cola de sync sin ella (`SyncRunner` reproduce al recuperar señal). Solo encola errores de RED (`isOfflineError`). Activo solo con Supabase.
- **WhatsApp:** links `wa.me` con `url_launcher` — [lib/core/whatsapp.dart](lib/core/whatsapp.dart) (leyenda de marketing al pie). No usar email.
- **PDF:** `pdf` + `printing` — [lib/core/pdf/pdf_service.dart](lib/core/pdf/pdf_service.dart) (recibo, reporte, ficha de cuenta, export ARCO; branding al pie). Fuente Plus Jakarta Sans embebida (`assets/fonts/`), también tema de la UI.
- **Desbloqueo rápido:** `local_auth` (huella) + PIN 4 dígitos hasheado en `flutter_secure_storage` — [lib/core/security/local_auth_service.dart](lib/core/security/local_auth_service.dart), gate en el router (`Routes.lock`), se re-arma al ir a segundo plano ([app.dart](lib/app.dart)). Capa SOBRE la sesión; el logout limpia el PIN.
- **Push:** FCM (`firebase_core`/`firebase_messaging`, init solo con `USE_SUPABASE`) — [lib/core/push/push_service.dart](lib/core/push/push_service.dart) guarda token en `device_tokens`. Primer plano: `flutter_local_notifications`. Servidor: Edge Function `send-push` + `pg_net` + trigger en `notifications`. Detalle en [docs/PUSH_FCM.md](docs/PUSH_FCM.md).
- **Realtime con app abierta:** [lib/providers/realtime_providers.dart](lib/providers/realtime_providers.dart) — websocket a `notifications`/`anomaly_reports`/`announcements`/`payments` que invalida providers; respaldo: refresco al volver de segundo plano y pull-to-refresh.
- **IDs:** UUID v4 generados en cliente ([lib/core/ids.dart](lib/core/ids.dart) `newId()`) — base del offline-first. Nunca ids tipo `'c-${timestamp}'`.
- **Modelos sin codegen:** mapeo JSON manual; claves = nombres de columna Postgres (snake_case).
- **Fechas en UTC** al persistir (fix global de zona horaria ya aplicado).

## Estructura de `lib/`

```
lib/
├── main.dart / app.dart           # entrypoint; MaterialApp.router + ciclo de vida (lock, push, resume)
├── core/                          # app_info (marca), app_config (backend), router, theme,
│                                  #   whatsapp, pdf/, security/, push/, ids, image_util
├── models/                        # entidades inmutables + fromJson/toJson (enums.dart = ENUMs Postgres)
├── data/
│   ├── repositories/repositories.dart   # interfaces (la UI solo conoce esto)
│   ├── mock/ | supabase/ | offline/ | local/
├── providers/                     # Riverpod: repository/session/data providers, payment_actions,
│                                  #   realtime_providers
└── features/                      # por rol: admin/ (Administrador), vocal/ (Auxiliar),
    │                              #   member/ (Habitante), super_user/ (Superadmin)
    ├── auth/, onboarding/, common/
```

Cada rol tiene su `*_shell` con `NavigationBar`. Los view models de pantallas complejas del admin viven en `features/admin/view_models/`.

## Lecciones del backend original (replicar en el proyecto nuevo)

El proyecto de El Agua ya pagó estos aprendizajes; al crear el esquema nuevo, aplicarlos desde el día 1:

- **RLS performante:** envolver `auth.uid()`/helpers en `(select …)` (evita re-evaluación por fila); una sola política permisiva por acción; políticas al rol `authenticated` (no `public`), salvo lecturas pre-login (`legal_documents`).
- **RLS a escala (P5):** para SELECT de tablas grandes (`payments`, `receipts`, `committee_members`) usar helpers set-based SIN argumento de fila (`my_staff_committees()`, `my_member_ids()` → `setof uuid`, `stable security definer`) en vez de `is_committee_staff(committee_id)` por fila. Medido: 6s→24ms. Las políticas de escritura sí pueden usar helpers por fila (operan sobre 1 fila).
- **Privacidad del habitante:** sus SELECT restringidos a sus propias filas; el staff ve su comité/inmueble; revocar `EXECUTE` de helpers a `anon`.
- **Índices de cobertura para TODAS las FKs** (24 en el original).
- **Notificaciones server-side:** un usuario no puede insertar notificaciones de otro → triggers `SECURITY DEFINER` (acuse, avisos, pagos, tarifa/cuota, anomalías/desperfectos). El fan-out de avisos solo llega a habitantes CON cuenta.
- **Realtime:** agregar las tablas a la publicación `supabase_realtime` (RLS aplica por suscriptor).
- **Auth:** correo + contraseña (JWT real → RLS con `auth.uid()`); trigger `on_auth_user_created` crea la fila de `public.users`; autovinculación por correo de fichas sin cuenta (`handle_new_user`); recuperación con OTP de 6 dígitos (plantilla vía Management API, `mailer_otp_length=6`); SMTP = Resend.
- **ARCO:** eliminación de cuenta = **anonimización en sitio** (el audit trail con FK `RESTRICT` impide hard-delete); bloquear si administra un inmueble; export de datos del titular en PDF.
- **INE:** comprimir al subir; al RECHAZAR se borran los objetos de Storage; al APROBAR se conservan como evidencia. Aplicar el mismo criterio al bucket de contratos.

## Comandos

Flutter 3.44.x / Dart 3.12.2. **El SDK NO está en el PATH** — está en `C:\src\flutter`. En PowerShell antepón:
```powershell
$env:Path = "C:\src\flutter\bin;$env:Path"
```

```bash
flutter pub get                 # dependencias (tras editar pubspec.yaml)
flutter run                     # correr en dispositivo/emulador (backend real de Inquilino Tolotec)
flutter run --dart-define=USE_SUPABASE=false   # correr con datos mock (sin backend)
flutter analyze                 # lint + análisis estático
flutter test                    # todos los tests
flutter test test/app_test.dart # un solo archivo
flutter build apk               # build Android
```

El paquete Dart se llama **`inquilino_tolotec`** (renombrado desde `aguaadmin` en `pubspec.yaml`): los imports absolutos son `package:inquilino_tolotec/...`.

Tests: 7 archivos (~54 tests) — `app_test.dart` y `widget_test.dart` (duplican, consolida al tocarlos), `offline_test.dart` (5 tests de caché/cola/replay: la red de seguridad al tocar la capa offline), `payment_flow_test.dart`, `view_models_test.dart`, `new_features_test.dart` (features de rentas) y `observations_test.dart` (20 tests, el más grande). No hardcodees textos de marca en tests: usa `AppInfo.name`/`AppInfo.tagline`.

## Restricciones de producto que guían cada decisión técnica

- **La app no maneja dinero.** Solo registra pagos de renta ya cobrados (efectivo/transferencia). Sin pasarela.
- **WhatsApp, no email.** Recibos, recordatorios manuales e invitaciones por `wa.me`.
- **Offline-first.** Consultas y registro de pagos funcionan sin conexión; sync automático. Android gama media-baja con 3G inestable.
- **Lenguaje 100% humano en español mexicano.** Nunca tecnicismos en UI ("módulo", "dashboard", "sincronización"). Sí: "tus habitantes", "tus inmuebles", "quién debe", "estado de cuenta". Solo español.
- **Accesibilidad 40-65+:** texto/botones grandes; máximo 3 toques por tarea (registrar pago en ~10s).
- **El recibo es marketing:** pie "Recibo generado con Inquilino TOLOTEC — inquilino.tolotec.com" (sale de `AppInfo.receiptFooter`).
- **Audit trail inmutable:** pagos se anulan con motivo, nunca se borran; cambios de cuota con historial.
- **Color primario** azul marino / verde agua (`Color(0xFF0F766E)`). Nada de neón.

Anti-features de v1 (ver brief): cobro en línea, marketplace de propiedades, buscar/seguir inmuebles, firma electrónica de contratos, chat, login social, multi-idioma, votaciones. No los implementes aunque parezcan útiles.

## Roles

Resumen; el inventario completo de funciones por rol vive en [FUNCIONALIDADES_POR_ROL.md](FUNCIONALIDADES_POR_ROL.md).

- **Administrador** (`admin`) — cliente que paga. Dueño de **N inmuebles**; los crea, edita, cambia entre ellos y los elimina (archivado lógico si tienen datos, ver migr. 058). Elige el **tipo de inmueble** (Renta/Residencial, define el vocabulario que ven sus residentes). Define cuota/periodicidad/día de pago y habitación por residente, sube contratos, configura "recordar X días antes", arma reportes a la medida (filtros + exportar PDF/imagen), y puede activar que sus residentes vean transparencia financiera (solo en Residencial).
- **Auxiliar** (`vocal`) — asignado a UN inmueble; registra pagos/recibos y ve avisos/desperfectos. NO ve reportes financieros ni gestión.
- **Residente** (`member`) — UNA cuenta = UN inmueble. Su estado de cuenta, pagos con acuse, avisos, su contrato, reportar desperfectos. Sin descubrimiento de inmuebles (solo invitación). Si su administrador activó transparencia, ve un resumen de recaudado/gastado (nunca pagos de otros residentes).
- **Superadmin** (`is_super_user`, José) — acceso global en 4 tabs: **Global** (administradores/inmuebles/residentes con desglose por rol), **Estado** (totales del sistema, auditoría de pagos, reportes de bug), **Administrar** (catálogos editables de formas de pago/categoría de gasto/tipos de desperfecto, cuentas, textos legales), **Perfil**. Verifica INE/inmuebles, **inhabilita/reactiva administradores** (congela sus inmuebles en solo lectura), recibe reportes de error de cualquier rol.
- **Cualquier rol** puede **reportar un error de la app** al Superadmin (texto + captura opcional, desde el Perfil), sin acuse de vuelta.
