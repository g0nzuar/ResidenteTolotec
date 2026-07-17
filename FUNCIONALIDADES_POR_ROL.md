# Funcionalidades de Inquilino Tolotec por rol

Inventario de todo lo que hoy hace la app, clasificado por rol. Es el estado **real del código** (no el roadmap): cada función listada existe en las pantallas y repositorios del proyecto. Para el porqué de producto ver [InquilinoTolotec_Brief.md](InquilinoTolotec_Brief.md); para arquitectura y glosario ver [CLAUDE.md](CLAUDE.md).

## Glosario UI ↔ código

La app se adaptó desde *El Agua* (comités de agua) a *rentas*. Los identificadores internos conservan el nombre viejo; solo cambia lo que ve el usuario:

| Producto (lo que ve el usuario) | Código / BD (rol o entidad interna) |
|---|---|
| **Administrador** | `UserRole.admin` (antes "Tesorero") |
| **Auxiliar** | `UserRole.vocal` (antes "Vocal") |
| **Residente** | `UserRole.member` (antes "Vecino"/"Habitante") |
| **Superadmin** | `is_super_user` |
| **Inmueble** | `Committee` / `committees` |
| **Desperfecto** | anomalía / `anomaly_reports` |
| **Cuota de renta** (por residente) | tarifa / `billing_*` |

Cada rol tiene su propio contenedor con barra de navegación: [admin_shell.dart](lib/features/admin/admin_shell.dart), [vocal_shell.dart](lib/features/vocal/vocal_shell.dart), [member_shell.dart](lib/features/member/member_shell.dart), [super_user_shell.dart](lib/features/super_user/super_user_shell.dart). El router ([app_router.dart](lib/core/router/app_router.dart)) manda a cada usuario a su shell según `roleDefault`/`isSuperUser`.

---

## Funcionalidades transversales (todos los roles)

Aplican a cualquier usuario autenticado, sin importar el rol.

### Cuenta y acceso
- **Registro** con correo + contraseña, aceptando términos/privacidad/deslinde ([register_screen.dart](lib/features/auth/register_screen.dart)).
- **Inicio de sesión** con mensajes de error en lenguaje humano ([login_screen.dart](lib/features/auth/login_screen.dart)).
- **Recuperación de contraseña** con código OTP de 6 dígitos al correo ([forgot_password_screen.dart](lib/features/auth/forgot_password_screen.dart)).
- **Onboarding** de bienvenida para usuarios sin sesión ([onboarding_screen.dart](lib/features/onboarding/onboarding_screen.dart)).
- **Aceptación legal obligatoria** (`LegalGate`): tras entrar, si faltan aceptar textos legales vigentes, se piden antes de usar la app.

### Seguridad del dispositivo
- **Desbloqueo rápido** con huella (`local_auth`) o **PIN de 4 dígitos** hasheado ([security_screen.dart](lib/features/auth/security_screen.dart), [local_auth_service.dart](lib/core/security/local_auth_service.dart)).
- El candado se **re-arma al volver de segundo plano** y se gestiona en el router (`Routes.lock`). El logout limpia el PIN.

### Privacidad y datos personales (derechos ARCO — LFPDPPP)
Sección compartida en el perfil de todos los roles ([account_management_section.dart](lib/features/common/account_management_section.dart)):
- **Acceso** al aviso de privacidad y términos en cualquier momento.
- **Portabilidad**: descargar mis datos en PDF (`exportMyData` → `PdfService.buildDataExport`).
- **Cancelación**: eliminar mi cuenta (anonimización en sitio; se bloquea si el usuario administra un inmueble).

### Notificaciones
- **Campana in-app** con badge de no leídas y **deep-link** al destino según el tipo ([notifications_screen.dart](lib/features/admin/notifications_screen.dart)).
- **Push FCM** con la app en segundo plano/cerrada; en primer plano usa notificaciones locales ([push_service.dart](lib/core/push/push_service.dart)).
- **Realtime**: con la app abierta, websocket a `notifications`/`anomaly_reports`/`announcements`/`payments` refresca las vistas en vivo ([realtime_providers.dart](lib/providers/realtime_providers.dart)).

### Reportar un error
- Cualquier usuario (Administrador, Auxiliar, Residente, Superadmin) puede **reportar un error de la app**: descripción + captura de pantalla opcional, sin necesidad de dar más datos ([report_bug_screen.dart](lib/features/common/report_bug_screen.dart), botón al fondo de [account_management_section.dart](lib/features/common/account_management_section.dart)). Le llega al Superadmin (Estado → Bugs); **sin acuse de vuelta** al usuario que reportó.

### Perfil (común)
- **Mis datos** (nombre, foto de perfil), **Seguridad (PIN/huella)** y **Cerrar sesión** ([role_profile_screen.dart](lib/features/common/role_profile_screen.dart), [profile_screen.dart](lib/features/admin/profile_screen.dart)).

### Base técnica que el usuario percibe
- **Offline-first**: consultar y (según rol) registrar funciona sin señal; los cambios se encolan y se sincronizan solos al recuperar internet. El inicio del admin muestra un aviso "X cambios guardados sin internet" ([offline_repositories.dart](lib/data/offline/offline_repositories.dart)).
- **Solo lectura por suspensión/congelado**: si el Superadmin inhabilita a un administrador, todo su mundo (él, sus auxiliares y residentes) queda en solo lectura con un banner visible ([read_only_banner.dart](lib/features/common/read_only_banner.dart)).
- **Español mexicano** en toda la UI; **WhatsApp** (no email) para compartir recibos/invitaciones; **PDF** con branding al pie.

---

## Administrador (`admin`) — el cliente que paga

Dueño de **N inmuebles**. Navegación de 3 pestañas: **Inicio · Administrar · Perfil**, más una barra superior con desperfectos y campana, y el conmutador de inmueble activo en el título ([admin_shell.dart](lib/features/admin/admin_shell.dart)).

### Inicio / Dashboard ([admin_dashboard_screen.dart](lib/features/admin/admin_dashboard_screen.dart))
- **Resumen del mes** del inmueble activo:
  - **Cobrado este mes** (monto + número de pagos) → abre el listado de cobros del mes ([collected_payments_screen.dart](lib/features/admin/collected_payments_screen.dart)).
  - **Ocupación de habitaciones** (% y ocupadas/totales) → catálogo de habitaciones.
  - **Al corriente** / **Deben** (conteos) → directorio de residentes filtrado por ese estado.
- **Acciones rápidas**: Registrar pago, Tus residentes, Reportes, Avisos y reuniones, Pagos y gastos.
- **Avisos recientes** del inmueble.
- Aviso de **cambios pendientes de sincronizar** cuando aplica.

### Gestión de inmuebles (1 admin : N inmuebles)
- **Mis inmuebles**: listar, cambiar el inmueble activo y **crear otro** ([my_committees_screen.dart](lib/features/admin/my_committees_screen.dart)). Oculta los archivados.
- **Crear inmueble** (también en onboarding si no tiene ninguno) ([create_committee_screen.dart](lib/features/admin/create_committee_screen.dart)).
- **Datos del inmueble**: nombre, dirección y ubicación estructurada (estado/municipio/localidad) ([committee_settings_screen.dart](lib/features/admin/committee_settings_screen.dart)).
- **Tipo de inmueble**: Renta (casero-inquilino) o Residencial (cuotas de mantenimiento), elegible al crear el inmueble y editable después. Cambia el vocabulario que ven admin y residentes ("renta"↔"cuota de mantenimiento", "inquilino"↔"vecino") sin tocar ningún dato ([CommitteeVocab](lib/core/committee_vocab.dart)).
- **Transparencia financiera opcional** (solo en inmuebles Residencial): interruptor "Compartir resumen de gastos con los vecinos" — si se activa, los residentes ven cuánto se recaudó y en qué se gastó (nunca pagos individuales de otros residentes).
- **Eliminar inmueble**: con datos → **archivado lógico** (preserva el historial); vacío → borrado real (`CommitteeRepository.archive`/`delete`).
- **Habitaciones**: catálogo de unidades del inmueble para asignarlas a residentes ([rooms_screen.dart](lib/features/admin/rooms_screen.dart)).

### Residentes ([residents_directory_screen.dart](lib/features/admin/residents_directory_screen.dart), [member_detail_screen.dart](lib/features/admin/member_detail_screen.dart))
- **Directorio global** multi-inmueble con filtros (al corriente/deben, por inmueble); abrir la ficha de otro inmueble cambia el activo primero.
- **Alta de residente** ([add_member_screen.dart](lib/features/admin/add_member_screen.dart)) y **edición** ([edit_member_screen.dart](lib/features/admin/edit_member_screen.dart)).
- **Dar de baja** (baja lógica) desde la ficha.
- **Estado de cuenta** del residente: adeudo, historial de pagos y acuses.
- **Cuota de renta por residente**: monto + periodicidad (Diaria, Semanal, Quincenal, Mensual, Bimestral, Semestral, Anual) + día/fecha de pago + fecha de fin opcional; los cambios generan **historial + notificación** al residente ([billing_view_model.dart](lib/features/admin/view_models/billing_view_model.dart)).
- **Asignar habitación** al residente.
- **Contrato firmado**: subir 1+ imágenes por residente a storage privado; el residente puede consultarlas ([member_contract_screen.dart](lib/features/admin/member_contract_screen.dart)).
- **Aprobar solicitudes** de residentes que piden unirse al inmueble ([join_requests_screen.dart](lib/features/admin/join_requests_screen.dart)).

### Pagos y recibos
- **Registrar pago** (forma de pago según el catálogo editable del Superadmin — efectivo/transferencia/cheque por default) con **concepto** libre (default "Renta" o "Cuota de mantenimiento", según el tipo de inmueble) y opción **pago único** (depósito/penalización que no baja el adeudo ni recorre el vencimiento) ([register_payment_screen.dart](lib/features/admin/register_payment_screen.dart), [register_payment_view_model.dart](lib/features/admin/view_models/register_payment_view_model.dart)). El monto se prellena con la cuota del residente.
- **Recibo** con acuse: se comparte por WhatsApp/PDF; el residente da su acuse de recibido ([receipt_screen.dart](lib/features/admin/receipt_screen.dart)).
- **Anular pago con motivo** (audit trail inmutable; nunca se borra).
- **Movimientos** (entró/salió/queda): pagos y gastos juntos ([payments_expenses_screen.dart](lib/features/admin/payments_expenses_screen.dart)).
- **Gastos** del inmueble por categoría ([expenses_screen.dart](lib/features/admin/expenses_screen.dart)).

### Armador de reportes ([reports_screen.dart](lib/features/admin/reports_screen.dart), [report_builder_view_model.dart](lib/features/admin/view_models/report_builder_view_model.dart))
- El administrador **arma su propio reporte** combinando filtros: **inmueble** (uno, varios o todos), **periodo** (este mes / 3 meses / año / todo / **rango de fechas personalizado**), **tipo de cobro** (normal o pago único), **forma de pago**, **residente** específico, **estado de cuenta** (deudores / al corriente), **categoría de gasto**, **habitación**.
- **Vista previa en vivo** (saldo, recaudado, gastado, residentes con adeudo) que se recalcula al cambiar cualquier filtro.
- **Exportar a PDF o a imagen** (la imagen es la primera página del PDF rasterizada).
- Sin reportes guardados/favoritos (decisión de producto: se arma y se exporta cada vez).

### Comunicación
- **Avisos** con vigencia (máx. 1 mes) y marca de "importante"; con acuses de lectura ([announcements_screen.dart](lib/features/admin/announcements_screen.dart)).
- **Reuniones** con convocatoria y asistencia; reporte PDF ([meetings_screen.dart](lib/features/admin/meetings_screen.dart)).
- Avisos y reuniones combinados en una vista de segmentos ([announcements_meetings_screen.dart](lib/features/admin/announcements_meetings_screen.dart)).
- **Desperfectos**: bandeja de reportes de los residentes, marcar como atendidos ([anomalies_screen.dart](lib/features/admin/anomalies_screen.dart)).

### Configuración
- **Recordatorios de renta**: cuántos días antes del vencimiento avisar (global por administrador, default 3) ([reminder_settings_screen.dart](lib/features/admin/reminder_settings_screen.dart)).
- **Verificación de identidad (INE)**: subir INE; sin aprobación la cuenta staff no opera (pantalla de cuenta inactiva con motivo de rechazo) ([ine_upload_screen.dart](lib/features/auth/ine_upload_screen.dart)).

---

## Auxiliar (`vocal`) — apoyo asignado a UN inmueble

Hereda la operación de cobro pero **no ve reportes financieros ni gestión**. Navegación de 4 pestañas: **Inicio · Cobrar · Avisos · Perfil** ([vocal_shell.dart](lib/features/vocal/vocal_shell.dart)).

- **Inicio**: conteo de pagos registrados y avisos del inmueble; barra superior con desperfectos y campana.
- **Cobrar**: registrar pagos a los residentes (misma pantalla de residentes/registro de pago que el admin) y **emitir recibos** (habilitado en la migr. 067).
- **Avisos y reuniones**: ver y crear avisos; ver reuniones (segmentos).
- **Desperfectos**: ver la bandeja de reportes del inmueble.
- **Notificaciones** (campana) y **Perfil** común (datos, seguridad, ARCO, cerrar sesión).
- **INE obligatoria**: igual que el admin, sin INE aprobada ve la pantalla de cuenta inactiva.
- Si su inmueble está **congelado** (admin suspendido), queda en solo lectura.

**No tiene**: reportes/balance, gestión de inmuebles, habitaciones, cuotas, contratos, recordatorios, aprobación de solicitudes.

---

## Residente (`member`) — UNA cuenta = UN inmueble

Solo consulta su información; entra por invitación/autovinculación por correo (sin descubrimiento de inmuebles). Navegación de 4 pestañas: **Inicio · Mis pagos · Avisos · Perfil** ([member_shell.dart](lib/features/member/member_shell.dart)).

### Inicio ("Mi cuenta")
- **Mi estado**: al corriente o con adeudo (tarjeta en verde/rojo).
- **Mi renta** (o **Mi cuota de mantenimiento**, según el tipo de inmueble): monto + periodicidad + **próximo vencimiento** + fin de contrato + habitación asignada.
- **Mi contrato**: consultar (solo lectura) las fotos del contrato firmado.
- **Mi inmueble**: ver el inmueble y sus responsables, con estado de verificación ([committee_profile_screen.dart](lib/features/member/committee_profile_screen.dart)).
- **"Cómo se usa la cuota"** (solo si el administrador activó transparencia, inmuebles Residencial): recaudado, gastado y lista de gastos recientes. Nunca muestra pagos de otros residentes.
- **Reportar desperfecto** ([report_anomaly_screen.dart](lib/features/member/report_anomaly_screen.dart)).
- **Avisos** del inmueble (importantes fijados arriba) y **Reuniones** convocadas.
- **Mis reportes**: seguimiento de sus desperfectos (pendiente/atendido).
- Si tuviera cuenta en varios inmuebles, puede **cambiar de inmueble activo**.

### Mis pagos
- **Historial de recibos** y, en cada uno, dar el **acuse de recibido** (notifica al administrador).

### Perfil
- Perfil común: datos, seguridad (PIN/huella), derechos ARCO, cerrar sesión.

Si su inmueble está **congelado**, ve un banner de solo lectura y no puede crear nuevos reportes.

**No tiene** (anti-features de v1): buscar/seguir inmuebles, cobro en línea, firma electrónica, chat.

---

## Superadmin (`is_super_user`, José) — acceso global

Administración y auditoría de toda la plataforma. Navegación de 4 pestañas: **Global · Estado · Administrar · Perfil** ([super_user_shell.dart](lib/features/super_user/super_user_shell.dart)).

### Global ([global_screen.dart](lib/features/super_user/global_screen.dart)) — 3 segmentos embebidos
- **Administradores**: inmuebles, auxiliares y residentes por administrador (desglose por rol: 1 admin fijo · N auxiliares · N residentes); **inhabilitar/reactivar** cuentas — inhabilitar **congela** todos sus inmuebles en solo lectura ([admins_screen.dart](lib/features/super_user/admins_screen.dart)). Badge de inmuebles pendientes de verificar en el tab.
- **Inmuebles**: ver todos, con sus 3 conteos por rol; **editar** datos de cualquiera y ver su padrón ([super_committee_screen.dart](lib/features/super_user/super_committee_screen.dart) vía [global_committees_screen.dart](lib/features/super_user/global_committees_screen.dart)); **verificar/desverificar** (notifica al administrador); **borrar**.
- **Residentes**: directorio GLOBAL de todos los residentes de todos los inmuebles del sistema, con buscador y filtro de estado ([global_residents_screen.dart](lib/features/super_user/global_residents_screen.dart)). Solo lectura: tocar uno abre el inmueble al que pertenece.

### Estado ([status_screen.dart](lib/features/super_user/status_screen.dart)) — encabezado fijo + 2 segmentos
- **Totales del sistema** (siempre visibles arriba): inmuebles, cuentas, ocupación de habitaciones, pagos registrados, total recaudado. (Deliberadamente **no** incluye uso de BD de Supabase/Firebase: expondría un token de Management API dentro del APK.)
- **Pagos**: auditoría global de pagos con filtro por inmueble.
- **Bugs**: reportes de error de cualquier rol (badge de pendientes); el detalle muestra descripción, **rol de quien reportó** (Administrador/Auxiliar/Residente/Superadmin), captura si la hay, e inmueble si aplica; botón "Marcar como atendido" ([bug_report_detail_screen.dart](lib/features/super_user/bug_report_detail_screen.dart)).

### Administrar ([manage_screen.dart](lib/features/super_user/manage_screen.dart))
- **Administrar catálogos** ([catalogs_screen.dart](lib/features/super_user/catalogs_screen.dart), 3 segmentos): **formas de pago** y **categorías de gasto** (editables — agregar, renombrar, activar/desactivar; "eliminar" nunca borra de verdad, para no romper el historial de pagos/gastos ya registrados) y **tipos de desperfecto** (catálogo simple de sugerencias, éste sí se borra de verdad).
- **Cuentas**: revisar y **aprobar/rechazar la INE** de cuentas staff (badge de pendientes; al rechazar se borran las imágenes de Storage, al aprobar se conservan como evidencia); editar rol/datos de cualquier cuenta ([UsersAdminScreen](lib/features/super_user/super_user_shell.dart)).
- **Textos legales**: **editar** los 3 textos (Términos, Privacidad, Deslinde) que cada usuario acepta al registrarse; versionados.
- **Aviso de privacidad y términos**: la misma vista de lectura que ve cualquier usuario.

### Previsualizar roles
- Puede **entrar como otro rol** para ver la app desde su perspectiva y **volver** a Superadmin (`previewingProvider` / `exitPreview`).

---

## Anti-features (NO existen por decisión de producto)

Ningún rol tiene: cobro/pasarela en línea, marketplace de propiedades, buscar/seguir inmuebles (lado residente), firma electrónica de contratos, chat, login social, multi-idioma ni votaciones. Ver el brief antes de proponer cualquiera.
