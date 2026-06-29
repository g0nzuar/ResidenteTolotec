# AguaAdmin — Análisis Arquitectura MVP

> Documento vivo: se actualiza con decisiones de diseño y requerimientos del producto.
> Sesión: Análisis inicial + decisiones técnicas (26/06/2026)

---

## 1. Visión Arquitectura General

```
┌─────────────────────────────────────────────────────────────┐
│                    CAPA PRESENTACIÓN                        │
│  ┌──────────────┬─────────────────┬───────────────┐         │
│  │  Flutter UI  │  Tesorero App   │   Vecino App  │         │
│  │ (iOS/Android │                 │   (simple)    │         │
│  │  /Web)       │   + Vocal Role  │               │         │
│  └──────────────┴─────────────────┴───────────────┘         │
│                          ↓                                   │
│              ┌────────────────────────┐                      │
│              │  State Management      │                      │
│              │  (Provider/Riverpod)   │                      │
│              └────────────────────────┘                      │
│                          ↓                                   │
├─────────────────────────────────────────────────────────────┤
│                  CAPA LÓGICA DE NEGOCIO                     │
│  ┌─────────────┬──────────────┬──────────────┐              │
│  │ Auth        │ Committee    │ Payment      │              │
│  │ Service     │ Management   │ Service      │              │
│  │ (PIN login) │ (CRUD comit) │ (offline)    │              │
│  └─────────────┴──────────────┴──────────────┘              │
│  ┌──────────────┬──────────────┬──────────────┐             │
│  │ Receipt      │ Report       │ Sync        │             │
│  │ Generator    │ Builder      │ Manager     │             │
│  │ (PDF)        │ (PDF/export) │ (offline→)  │             │
│  └──────────────┴──────────────┴──────────────┘             │
│                          ↓                                   │
├─────────────────────────────────────────────────────────────┤
│                   CAPA DATOS & CACHE                        │
│  ┌──────────────────────────────────────────────┐           │
│  │ Local Database (Hive/Isar)                   │           │
│  │ Cache: vecinos, pagos, estado comité         │           │
│  └──────────────────────────────────────────────┘           │
│                          ↓                                   │
│  ┌──────────────────────────────────────────────┐           │
│  │ Supabase API (PostgreSQL)                    │           │
│  │ Auth | Realtime | Storage (para PDFs)       │           │
│  └──────────────────────────────────────────────┘           │
└─────────────────────────────────────────────────────────────┘
```

### Características clave:
- **Offline-first**: lectura local instantánea, sync automático
- **Single codebase**: iOS + Android + Web desde Flutter
- **Role-based access**: Tesorero | Vocal | Vecino (controles diferentes)
- **Multi-tenancy**: Un tesorero → múltiples comités
- **Audit trail**: Todos los pagos inmutables

---

## 2. Capas Técnicas Detalladas

### 2.1 CAPA PRESENTACIÓN

**Estructura de Pantallas:**

```
┌─ ROOT
│  ├─ Splash Screen (load cached user)
│  └─ Auth Stack
│     ├─ Login (PIN entry)
│     ├─ Register (foto + datos obligatorios, especificar rol: comité o vecino)
│     └─ Forgot PIN
│
└─ Main App (después de login)
   ├─ Tesorero/Admin
   │  ├─ Dashboard (resumen mes, avisos, pagos del mes)
   │  ├─ Vecinos (clasificados: PAGADOS | MOROSOS + etiqueta periodos vencidos)
   │  ├─ Cobros (registrar pago, recibos, historial detallado)
   │  ├─ Gastos (CRUD gastos comité)
   │  ├─ Avisos (crear/editar anuncios para comunidad)
   │  ├─ Reportes (PDF asamblea, Excel export, auditoría)
   │  ├─ Perfil (nombre, datos, foto - OBLIGATORIO EN ONBOARDING)
   │  ├─ Configuración Tarifa (cuota, periodicidad, cambios notifican vecinos)
   │  └─ Configuración Comité (banco, vocales, empresa, emergencia)
   │
   ├─ Vocal (colector)
   │  ├─ Dashboard (pagos HOY, notificaciones, avisos, estado)
   │  ├─ Registrar Pago (flujo rápido)
   │  ├─ Ver Avisos
   │  └─ Mi Perfil (nombre, datos, foto)
   │
   ├─ Vecino (usuario final)
   │  ├─ Dashboard (notificaciones, avisos, pagos pendientes, estado actual)
   │  ├─ Mi Historial (resumen pagos año, estado deuda)
   │  ├─ Mis Pagos (listado con recibos)
   │  │  └─ Detalle Recibo (admin info, monto, periodo, detalles, timestamp envío)
   │  │     └─ Botón ACUSE RECIBIDO (genera notificación tesorero + etiqueta en recibo)
   │  ├─ Avisos (anuncios comité)
   │  └─ Mi Perfil (nombre, datos, foto)
   │
   └─ Super Usuario (José - admin global)
      ├─ Dashboard Global (estadísticas, comités activos, alertas)
      ├─ Gestión Comités (crear, suspender, revisar)
      ├─ Auditoría (todos los pagos, cambios, acciones)
      ├─ Configuración del Sistema (límites, políticas)
      └─ Panel de Soporte (resolver issues)
```

**Componentes Reutilizables:**
- `PaymentCard`: muestra pago con estado acuse recibido
- `MemberTile`: miembro + estado + etiqueta periodos morosos
- `ReceiptPDF`: template profesional con info admin + detalles
- `NotificationBanner`: avisos cambios tarifa + notificaciones críticas
- `AnnouncementCard`: tarjeta de avisos/comunicados
- `BottomActionBar`: acciones rápidas (registrar pago, crear aviso)
- `OfflineIndicator`: estado de conexión
- `ProfilePhotoUpload`: foto obligatoria en perfil

---

### 2.2 CAPA LÓGICA DE NEGOCIO (Services)

```dart
// Estructura de servicios sugerida:

lib/services/
├── auth_service.dart
│  ├── loginWithPIN(pin, committee_id)
│  ├── registerUser(phone, pin)
│  ├── logoutUser()
│  └── recoverPIN(email)
│
├── committee_service.dart
│  ├── createCommittee(name, members_list)
│  ├── getCommittees(user_id)
│  ├── updateCommittee(data)
│  └── switchCommittee(committee_id)
│
├── member_service.dart
│  ├── addMember(committee_id, member_data)
│  ├── getMembers(committee_id)
│  ├── updateMemberStatus(member_id, status)
│  └── getMemberPaymentHistory(member_id)
│
├── payment_service.dart
│  ├── registerPayment(member_id, amount, date)  ← OFFLINE-CAPABLE
│  ├── getPayments(committee_id, month)
│  ├── undoPayment(payment_id, note)  ← AUDIT TRAIL
│  ├── syncPaymentsFromLocal()
│  └── getPaymentsByMonth(month)
│
├── expense_service.dart
│  ├── registerExpense(committee_id, type, amount)
│  ├── getExpenses(committee_id, month)
│  └── getCategoryExpenses(committee_id)
│
├── receipt_service.dart
│  ├── generatePDF(member_id, month, admin_info)
│  ├── shareViaWhatsApp(receipt_url)
│  ├── emailReceipt(member_email)
│  ├── markAcknowledged(receipt_id, timestamp)  ← ACUSE RECIBIDO
│  ├── notifyAcknowledgement(receipt_id)  ← NOTIFICA TESORERO
│  └── storeReceiptLocally(pdf_bytes)
│
├── report_service.dart
│  ├── generateMonthlyReport(committee_id, month)
│  ├── getCommitteeBalance()
│  ├── getDebtorsList(delinquent_periods)  ← CON ETIQUETA PERIODOS
│  ├── exportToExcel(data)
│  ├── generateAssemblyPDF()
│  └── getAuditLog(committee_id)  ← PARA SUPER USUARIO
│
├── sync_service.dart
│  ├── syncToSupabase()  ← OFFLINE SYNC
│  ├── checkConnectivity()
│  ├── queueForSync(operation)
│  └── handleConflicts()
│
├── announcement_service.dart
│  ├── createAnnouncement(committee_id, title, content, created_by)
│  ├── getAnnouncements(committee_id, limit)
│  ├── updateAnnouncement(announcement_id, data)
│  ├── deleteAnnouncement(announcement_id)
│  └── notifyVecinos(announcement_id)  ← ENVÍA A DASHBOARD VECINO
│
├── notification_service.dart
│  ├── createNotification(user_id, type, title, data)
│  ├── getNotifications(user_id, limit)
│  ├── markAsRead(notification_id)
│  └── subscribeToRealtime(user_id)  ← PARA ALERTAS EN TIEMPO REAL
│
├── tariff_service.dart
│  ├── updateTariff(committee_id, new_amount, periodicidad)
│  ├── notifyTariffChange(committee_id)  ← NOTIFICA A TODOS VECINOS
│  └── getTariffHistory(committee_id)
│
└── role_service.dart
   ├── getUserRole(user_id, committee_id)
   ├── canViewReports(user)
   ├── canEditMembers(user)
   ├── canRegisterPayment(user)
   ├── canCreateAnnouncements(user)
   └── isSuperUser(user_id)  ← PARA ACCESO GLOBAL
```

**Patrón de Sync Offline:**
```
┌────────────────────────────────┐
│ Tesorero registra pago offline │
└────────────────┬───────────────┘
                 ↓
    ┌─────────────────────────┐
    │ Guardado en Base Datos  │ ← HIVE/ISAR
    │ Local Instantáneamente  │
    └────────┬────────────────┘
             ↓
    ┌──────────────────────────┐
    │ UI Actualizada (offline) │
    └────────┬─────────────────┘
             ↓
    ┌─────────────────────────────┐
    │ Detecta conexión disponible │
    └────────┬────────────────────┘
             ↓
    ┌──────────────────────────────┐
    │ Sync automático a Supabase   │
    │ (background thread)          │
    └──────────────────────────────┘
```

---

### 2.3 CAPA DATOS Y CACHE

**Local Database (Hive o Isar):**
- Tabla: `cached_members` - lista de vecinos
- Tabla: `cached_payments` - pagos del mes actual
- Tabla: `sync_queue` - operaciones pendientes de sync
- Tabla: `user_session` - datos usuario en sesión
- Tabla: `committee_context` - comité activo

**Ventaja:** Carga instantánea sin latencia, funciona sin internet

**Supabase (PostgreSQL Remote):**
- BD completa, fuente única de verdad
- RLS (Row Level Security) para multi-tenancy
- Realtime subscriptions (opcional, para alertas)
- Storage para PDFs

---

## 3. Modelo de Datos (Supabase)

### Tablas Principales:

#### 3.1 `users`
```sql
- user_id (UUID, PK)
- phone (VARCHAR, unique) ← identificador principal
- pin_hash (VARCHAR) ← PIN hasheado
- email (VARCHAR, nullable)
- name (VARCHAR)
- photo_url (VARCHAR, nullable) ← OBLIGATORIO EN ONBOARDING
- role_default (ENUM: 'admin' | 'vocal' | 'member')
- active_committee_id (UUID, FK) ← comité seleccionado
- is_super_user (BOOLEAN, default: false)  ← PARA JOSÉ
- created_at (TIMESTAMP)
- last_login (TIMESTAMP)
- data_exported_at (TIMESTAMP, nullable) ← para auditoria
```

#### 3.2 `committees`
```sql
- committee_id (UUID, PK)
- name (VARCHAR) ← nombre comité
- location (VARCHAR, nullable) ← dirección/colonia
- admin_id (UUID, FK → users) ← tesorero propietario
- tariff_per_month (DECIMAL) ← tarifa mensual por toma
- billing_frequency (ENUM: 'monthly' | 'bimonthly' | 'quarterly')  ← PERIODICIDAD
- bank_account (VARCHAR, nullable) ← cuenta transferencia
- emergency_contact (VARCHAR, nullable)
- subscription_tier (ENUM: 'free' | 'basic' | 'standard' | 'complete')
- max_members (INT) ← límite según suscripción
- is_active (BOOLEAN)
- created_at (TIMESTAMP)
- updated_at (TIMESTAMP)
```

#### 3.3 `committee_members`
```sql
- member_id (UUID, PK)
- committee_id (UUID, FK)
- name (VARCHAR)
- service_number (INT) ← número de toma
- address (VARCHAR, nullable)
- phone (VARCHAR, nullable)
- email (VARCHAR, nullable)
- status (ENUM: 'active' | 'inactive' | 'delinquent')
- debt_current_month (DECIMAL)
- debt_total (DECIMAL)
- months_past_due (INT)
- date_joined (TIMESTAMP)
- date_suspended (TIMESTAMP, nullable)
```

#### 3.4 `payments`
```sql
- payment_id (UUID, PK)
- committee_id (UUID, FK)
- member_id (UUID, FK → committee_members)
- amount (DECIMAL)
- payment_date (DATE)
- payment_time (TIME)
- month_covered (MONTH) ← ej: '2026-06'
- registered_by_id (UUID, FK → users) ← quién registró
- payment_method (ENUM: 'cash' | 'transfer' | 'check')
- receipt_number (VARCHAR, nullable)
- notes (VARCHAR, nullable)
- is_cancelled (BOOLEAN)
- cancellation_reason (VARCHAR, nullable)
- cancelled_by_id (UUID, nullable)
- created_at (TIMESTAMP)
- updated_at (TIMESTAMP)
- synced_at (TIMESTAMP, nullable) ← control offline
```

#### 3.5 `expenses`
```sql
- expense_id (UUID, PK)
- committee_id (UUID, FK)
- category (ENUM: 'chlorine'|'electricity'|'maintenance'|'labor'|'other')
- description (VARCHAR)
- amount (DECIMAL)
- expense_date (DATE)
- registered_by_id (UUID, FK → users)
- receipt_file_url (VARCHAR, nullable)
- created_at (TIMESTAMP)
- updated_at (TIMESTAMP)
```

#### 3.6 `committee_roles`
```sql
- role_id (UUID, PK)
- committee_id (UUID, FK)
- user_id (UUID, FK)
- role (ENUM: 'admin' | 'vocal' | 'viewer')
- can_register_payments (BOOLEAN)
- can_edit_members (BOOLEAN)
- can_view_reports (BOOLEAN)
- can_manage_expenses (BOOLEAN)
- can_manage_roles (BOOLEAN)
- assigned_at (TIMESTAMP)
- assigned_by_id (UUID)
```

#### 3.7 `receipts` (para auditoría)
```sql
- receipt_id (UUID, PK)
- payment_id (UUID, FK)
- committee_id (UUID, FK)
- member_id (UUID, FK → committee_members)  ← vecino dueño del recibo
- issued_by_admin_id (UUID, FK → users)  ← ADMIN QUE EMITIÓ (su perfil se muestra al vecino)
- description (VARCHAR, nullable)  ← concepto, ej. "Cuota de agua"
- details (TEXT, nullable)  ← detalles adicionales (texto libre del tesorero)
- pdf_url (VARCHAR) ← URL en Supabase Storage
- generated_at (TIMESTAMP)
- sent_via (ENUM: 'whatsapp' | 'email' | 'downloaded')
- sent_at (TIMESTAMP, nullable)
- acknowledged_at (TIMESTAMP, nullable)  ← ACUSE RECIBIDO POR VECINO
- acknowledged_by_id (UUID, nullable)  ← QUIÉN HIZO ACUSE
```

> El recibo que ve el vecino muestra: datos del admin emisor (de su perfil),
> monto y periodo (derivados de `payments`), `description`, `details`, el
> `sent_at` y un botón de ACUSE RECIBIDO que setea `acknowledged_at` y notifica
> al tesorero. El comité (admin) ve este mismo recibo por cada pago.

#### 3.8 `announcements` (avisos a la comunidad)
```sql
- announcement_id (UUID, PK)
- committee_id (UUID, FK)
- title (VARCHAR)
- content (TEXT)
- created_by_id (UUID, FK → users)  ← TESORERO O VOCAL
- created_at (TIMESTAMP)
- updated_at (TIMESTAMP)
- is_active (BOOLEAN, default: true)
- expires_at (TIMESTAMP, nullable)
```

#### 3.9 `notifications` (notificaciones a usuarios)
```sql
- notification_id (UUID, PK)
- user_id (UUID, FK)
- type (ENUM: 'payment_received' | 'tariff_changed' | 'new_announcement' | 'payment_pending' | 'receipt_acknowledged')
- title (VARCHAR)
- description (TEXT, nullable)
- data (JSONB, nullable)  ← datos adicionales para contexto
- is_read (BOOLEAN, default: false)
- created_at (TIMESTAMP)
- read_at (TIMESTAMP, nullable)
```

#### 3.10 `tariff_history` (auditoría de cambios de tarifa)
```sql
- tariff_history_id (UUID, PK)
- committee_id (UUID, FK)
- old_amount (DECIMAL)
- new_amount (DECIMAL)
- old_frequency (VARCHAR)
- new_frequency (VARCHAR)
- changed_by_id (UUID, FK → users)
- effective_date (DATE)
- created_at (TIMESTAMP)
```

---

## 4. Flujos Críticos

### Flujo 1: Onboarding Tesorero (< 5 minutos)

```
1. Splash screen
   ↓
2. "¿Tienes PIN?" NO
   ↓
3. Registro: teléfono + PIN 4 dígitos + nombre
   ↓
4. Crear comité: nombre, número de vecinos, tarifa
   ↓
5. Importar/Agregar vecinos: form simple
   (O cargar CSV)
   ↓
6. ✓ "¡Listo! Tu comité está creado"
   (Dashboard vacío pero funcional)
```

### Flujo 2: Registrar Pago (10 segundos)

```
1. Tesorero abre app
   ↓
2. Dashboard muestra: "Quién debe HOY"
   (lista de miembros sin pago del mes)
   ↓
3. Busca vecino por nombre/número toma
   ↓
4. Toca "Registrar Pago"
   ↓
5. Confirma: nombre, monto, fecha (pre-llenada)
   ↓
6. ✓ Pago registrado (offline, sync automático)
   | Opción: "Generar recibo" → PDF + WhatsApp
```

### Flujo 3: Sync Offline → Online

```
ESCENARIO: Tesorero sin internet, registra 5 pagos

1. Cada pago se guarda localmente (Hive)
   status = 'pending_sync'

2. Cuando detecta conexión:
   - Sync Service se activa (background)
   - Envía todos los pagos pending_sync a Supabase
   - Supabase retorna confirmación + IDs reales
   - Marca como synced_at = now()
   - Borra del local (opcional: guardar copia)

3. Si error de sync:
   - Reintenta cada 30 seg (max 3 veces)
   - Muestra notificación: "No pudimos sincronizar"
   - Permite reintentar manual

4. Conflicto detectado:
   (ej: pago ya existe en BD remota)
   - Muestra "Este pago ya estaba registrado"
   - Usuario elige: desechar o duplicar
```

### Flujo 4: Generar Recibo + Enviar WhatsApp

```
1. Tesorero registra pago (online u offline)
   ↓
2. Sistema genera recibo PDF automáticamente
   - Datos: nombre comité, fecha, monto, saldo
   - QR opcional: para verificación (v1.1)
   ↓
3. Tesorero puede:
   a) "Compartir por WhatsApp" → abre wa.me con PDF
   b) "Descargar" → guarda en dispositivo
   c) "Enviar por email" → solo si tiene email del vecino
   ↓
4. Si WhatsApp:
   - Enlace wa.me/[telefono_vecino]?text=[mensaje_prearmado]
   - Mensaje: "Pago recibido: $X por mes [mes]. Saldo: $Y"
   - PDF se adjunta si es posible, si no va URL descargable
```

### Flujo 5: Acuse Recibido (Vecino confirma recibo)

```
1. Vecino abre app → Dashboard
   ↓
2. Ve notificación: "Nuevo recibo disponible"
   ↓
3. Accede a "Mis Pagos" → toca recibo
   ↓
4. Detalle recibo: admin info, monto, periodo, detalles, timestamp
   ↓
5. Botón "ACUSE RECIBIDO"
   ↓
6. ✓ Sistema registra:
   - timestamp de acuse
   - usuario_id que lo confirmó
   - Etiqueta en recibo: "Recibido: [fecha] [hora]"
   ↓
7. Tesorero recibe notificación en tiempo real:
   "Vecino X confirmó recibo de pago [mes]"
```

### Flujo 6: Cambiar Tarifa + Notificar

```
1. Tesorero en Configuración → Tarifa
   ↓
2. Cambia: monto y/o periodicidad
   ↓
3. ✓ Sistema:
   - Registra cambio en tariff_history (auditoría)
   - Crea notificaciones para TODOS los vecinos del comité
   - Notificación en Dashboard: "Cambio de tarifa: nuevo monto $X, efectivo [fecha]"
   - Envía notificación push (si está disponible)
   ↓
4. Vecino ve cambio en Dashboard
```

---

## 5. Consideraciones de Seguridad

### Autenticación
- ✓ PIN de 4 dígitos hasheado (bcrypt)
- ✓ Sesión en memoria + refresh token en Supabase
- ✓ Auto-logout después de 15 min inactividad
- ✓ Recuperación de PIN vía teléfono/email

### Autorización (RLS en Supabase)
```sql
-- Super Usuario ve todo
SELECT * FROM committees WHERE true  ← sin restricción

-- Tesorero solo ve sus comités
SELECT * FROM committees
WHERE admin_id = current_user_id

-- Vocal solo ve su comité asignado
SELECT * FROM committee_members
WHERE committee_id IN (
  SELECT committee_id FROM committee_roles
  WHERE user_id = current_user_id AND role = 'vocal'
)

-- Vecino solo ve su propia cuenta
SELECT * FROM committee_members
WHERE user_id = current_user_id

-- Avisos: todos ven avisos activos de su comité
SELECT * FROM announcements
WHERE committee_id = (SELECT active_committee_id FROM users WHERE user_id = current_user_id)
  AND is_active = true AND (expires_at IS NULL OR expires_at > now())
```

### Datos Sensibles
- ✓ PIN nunca en logs
- ✓ Foto de perfil: almacenada en Supabase Storage con acceso controlado
- ✓ Pagos con audit trail completo (no borrables, solo anulables)
- ✓ Super Usuario tiene acceso de auditoría total
- ✓ Exportación de datos sin restricciones (copy de datos del usuario)
- ✓ Encriptación en tránsito (HTTPS)

---

## 6. Infraestructura & DevOps

### Supabase Setup
```
Proyecto Supabase
├── Database (PostgreSQL)
│  └── Tablas como 3.1-3.7
├── Auth (no usado para PIN, manual)
├── Storage (para PDFs de recibos)
├── Realtime (opcional, para alertas)
└── Edge Functions (opcional, para reportes async)
```

### Flutter App
```
├── Frontend Flutter
│  ├── iOS (compilar en Mac o usar compiladores online)
│  ├── Android (APK/AAB)
│  └── Web (compilar a JS)
├── Local storage (Hive/Isar para cache)
└── Supabase SDK (oficial para Dart/Flutter)
```

### CI/CD (opcional)
- GitHub Actions para builds automáticos
- Testing en cada push
- Distribución: App Store, Play Store, web

---

## 7. Dependencias Principales (Flutter)

```yaml
# Supabase
supabase_flutter: ^1.10.0
supabase: ^1.10.0

# Local database
hive: ^2.2.0
hive_flutter: ^1.1.0
# ó
isar: ^3.1.0

# State management
riverpod: ^2.4.0  # ó provider: ^6.0.0

# PDF Generation
pdf: ^3.10.0
printing: ^5.11.0

# Offline/Sync
connectivity_plus: ^5.0.0
workmanager: ^0.4.0  # background tasks

# UI
get: ^4.6.0  # routing
flutter_localizations: # para español

# Security
flutter_secure_storage: ^9.0.0  # para PIN local
```

---

## 8. Timeline Estimado (MVP 3-4 semanas)

### Semana 1: Setup + Auth + Base de Datos
- [ ] Flutter project setup
- [ ] Supabase project setup + tablas
- [ ] Autenticación (PIN login + register)
- [ ] UI básica: login, registro, splash

### Semana 2: Core Features - Tesorero
- [ ] CRUD comités y vecinos (con foto obligatoria)
- [ ] Dashboard (resumen mes, avisos)
- [ ] Pantalla de vecinos (clasificar: pagados vs morosos + etiqueta periodos)
- [ ] Offline sync setup

### Semana 3: Pagos + Recibos + Avisos
- [ ] Registrar pago (online y offline)
- [ ] Generar recibo PDF con info admin + acuse recibido
- [ ] Integración WhatsApp (wa.me links)
- [ ] Historial de pagos con acuses
- [ ] Crear avisos (tesorero + vocal)

### Semana 4: Reportes + Roles + Tarifa + Testing
- [ ] Reportes (PDF para asamblea, Excel export con auditoría)
- [ ] Cambiar tarifa + notificar a vecinos
- [ ] Roles: Vocal + Vecino + Super Usuario
- [ ] Notificaciones (realtime para acuses + cambios tarifa)
- [ ] Testing + bugfixes
- [ ] Publicación (versión alpha)

---

## 9. Resumen de Cambios Realizados en Refinamiento

✅ **Nuevas Pantallas:**
- Perfil (obligatorio en onboarding con foto)
- Configuración Tarifa (con notificación a vecinos)
- Avisos (tesorero + vocal pueden crear)
- Dashboard vecino mejorado (notificaciones, avisos, pagos)
- Super Usuario (admin global de José)

✅ **Nuevas Funcionalidades:**
- Acuse recibido (confirma lectura de recibo + notifica tesorero)
- Cambio de tarifa notifica a todos los vecinos
- Etiqueta de periodos vencidos en morosos
- Fotos de perfil obligatorias
- Avisos comunitarios (anuncios)
- Auditoría completa para super usuario

✅ **Nuevas Tablas:**
- `announcements` (avisos)
- `notifications` (notificaciones)
- `tariff_history` (cambios de tarifa)
- Campos actualizados en: users, committees, receipts

✅ **Nuevos Servicios:**
- announcement_service
- notification_service
- tariff_service

---

## 10. Próximos Pasos

1. **Diseño de UI (Stitch):** Una vez la app esté en versión inicial con navegación tangible
2. **Setup de Proyecto:** Flutter + Supabase (cuando confirmes esta arquitectura)
3. **Desarrollo MVP:** Seguir el timeline semana por semana
4. **Testing:** Alpha con tesorero real antes de publicar

---

*Documento actualizado: 26/06/2026 — Refinamiento con observaciones del usuario*
*Estado: Arquitectura CONFIRMADA, listo para Setup de Proyecto*
