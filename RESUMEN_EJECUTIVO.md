# AguaAdmin — Resumen Ejecutivo (Post Refinamiento)

**Estado:** ✅ Arquitectura CONFIRMADA, listo para SETUP DE PROYECTO  
**Fecha:** 26/06/2026  
**Responsable:** José

---

## 📱 Visión de Producto (Refinado)

**AguaAdmin** es una app móvil (iOS + Android) + web PWA para tesoreros de comités de agua que:
- Registran pagos de vecinos en 10 segundos (offline capable)
- Generan recibos digitales automáticos + WhatsApp
- Envían avisos a la comunidad
- Rendimiento de cuentas transparente en asambleas
- Controlan cambios de tarifa y notifican instantáneamente

**NO toca dinero** — solo registra y reporta.

---

## 👥 Usuarios y Roles

### 1. Tesorero/Admin (cliente que paga)
**Pantallas principales:**
- Dashboard (resumen mes, avisos, notificaciones)
- Vecinos (clasificados: PAGADOS | MOROSOS + etiqueta periodos)
- Cobros (registrar pago, recibos, historial)
- Avisos (crear anuncios para comunidad)
- Configuración Perfil (obligatorio: datos + foto)
- Configuración Tarifa (cambios notifican a vecinos)
- Reportes (PDF asamblea, Excel export)

**Acciones críticas:**
- Registrar pago en 10 segundos
- Ver quién debe y cuántos periodos vencidos
- Generar recibo PDF + enviar WhatsApp
- Recibir notificación cuando vecino confirma recibo
- Cambiar tarifa → notifica automáticamente a todos vecinos
- Ver reportes auditados

### 2. Vocal (colector)
**Pantallas principales:**
- Dashboard simplificado (pagos HOY, notificaciones, avisos)
- Registrar Pago (flujo rápido)
- Ver Avisos
- Mi Perfil (obligatorio: datos + foto)

**Permisos:**
- Puede registrar pagos
- Ve avisos
- NO ve reportes financieros ni gestión

### 3. Vecino/Residente (usuario final)
**Pantallas principales:**
- Dashboard (notificaciones, avisos, pagos pendientes, estado actual)
- Mi Historial (resumen pagos año, estado deuda)
- Mis Pagos (listado con recibos)
  - Detalle recibo: admin info, monto, periodo, detalles, timestamp
  - **Botón ACUSE RECIBIDO** → notifica tesorero + etiqueta recibo
- Avisos (anuncios comité)
- Mi Perfil (obligatorio: datos + foto)

**Lo que ve:**
- Solo sus propios pagos y deuda
- Avisos de la comunidad
- Cambios de tarifa
- Notificaciones de pagos pendientes

### 4. Super Usuario (José)
**Pantallas principales:**
- Dashboard Global (estadísticas, comités activos, alertas)
- Gestión Comités (crear, suspender, revisar)
- Auditoría (todos los pagos, cambios, acciones)
- Configuración del Sistema
- Panel de Soporte

**Acceso:**
- Total a todo (leer, editar, eliminar)
- Ver reportes de todos los comités
- Resolver problemas críticos

---

## ⭐ Funcionalidades MVP (Primarias)

### 1. Autenticación y Onboarding
```
PIN de 4 dígitos + foto obligatoria
Duración: < 5 minutos
Pasos: teléfono → PIN → nombre → foto → crear comité → agregar vecinos
```

### 2. Registrar Pagos (10 segundos)
```
Dashboard → Buscar vecino → "Registrar Pago" → Confirmar → ✓
Funciona OFFLINE, sync automático cuando hay conexión
```

### 3. Recibos Inteligentes
```
Se generan automáticamente al registrar pago
Incluyen: admin info, monto, periodo, detalles, timestamp
Se pueden enviar por WhatsApp con wa.me links
```

### 4. Acuse Recibido (Confirmación de Lectura)
```
Vecino abre recibo → botón "ACUSE RECIBIDO"
Sistema registra timestamp + etiqueta recibo
Tesorero recibe notificación en TIEMPO REAL
```

### 5. Cambio de Tarifa con Notificación
```
Tesorero en Configuración → cambia monto/periodicidad
Sistema notifica automáticamente a TODOS los vecinos
Registro en auditoría (tariff_history)
```

### 6. Avisos Comunitarios
```
Tesorero o Vocal puede crear avisos
Aparecen en Dashboard del Vecino
Notificaciones en tiempo real
```

### 7. Clasificación Inteligente de Morosos
```
Listado: PAGADOS | MOROSOS
Etiqueta de periodos: "debe 2 meses", "debe 5 meses", etc.
Visual inmediato del tesorero
```

### 8. Reportes para Asamblea
```
PDF profesional con: ingresos, gastos, saldo, morosos, movimientos
Excel export sin restricciones
Auditoría completa disponible
```

---

## 🗄️ Modelo de Datos (Resumen)

**10 Tablas Principales:**

| Tabla | Propósito |
|-------|-----------|
| `users` | Tesorero, vocales, vecinos, super usuario + foto |
| `committees` | Comités con tarifa, periodicidad, datos banco |
| `committee_members` | Vecinos del comité + estado deuda |
| `payments` | Historial de pagos con auditoría |
| `receipts` | Recibos con acuse recibido + timestamp |
| `expenses` | Gastos del comité (cloro, electricidad, etc.) |
| `committee_roles` | Roles: admin, vocal, viewer |
| `announcements` | Avisos comunitarios |
| `notifications` | Notificaciones a usuarios |
| `tariff_history` | Cambios de tarifa para auditoría |

**Campos clave:**
- `photo_url` en users (obligatorio)
- `is_super_user` en users (para José)
- `billing_frequency` en committees (mensual/bimestral/trimestral)
- `acknowledged_at` en receipts (timestamp acuse recibido)

---

## 🛠️ Stack Técnico

| Componente | Tecnología |
|-----------|-----------|
| Frontend | Flutter (iOS + Android + Web) |
| Backend | Supabase (PostgreSQL + Auth) |
| DB Local | Hive o Isar (cache offline) |
| State Mgmt | Provider o Riverpod |
| PDFs | `pdf` + `printing` packages |
| Offline | `connectivity_plus` + background sync |
| Storage | Supabase Storage (fotos + PDFs) |
| Autenticación | PIN custom (no OAuth) |

**Ventajas:**
- Mismo código para 3 plataformas
- Funciona en Android gama media-baja (3-4 años atrás)
- Offline-first (registrar sin internet)
- Pocas dependencias externas
- Escalable para 1000s de comités

---

## 📅 Timeline MVP (3-4 semanas)

| Semana | Hito |
|--------|------|
| 1 | Setup Flutter + Supabase + Auth + UI básica |
| 2 | CRUD comités/vecinos + Dashboard tesorero |
| 3 | Pagos + Recibos + Avisos + Acuse recibido |
| 4 | Reportes + Tarifa notificaciones + Roles + Testing |
| Final | Alpha release (versión inicial) |

---

## 📋 Decisiones Confirmadas

✅ **Sin Diseño Stitch Previo**  
- Construir app primero con arquitectura clara
- Cuando esté en versión inicial/navegación tangible → hacer diseños Stitch
- Luego ajustar interfaz basado en diseños

✅ **Monetización en v1.0**  
- MVP gratuito para validación
- Limites: 30 tomas gratis (después será plan básico)
- Planes de pago: Básico ($299), Estándar ($399), Completo ($499)

✅ **Métodos de Pago**  
- OXXO Pay (crítico — muchos sin tarjeta)
- Transferencia bancaria
- Tarjeta de crédito

✅ **Seguridad**  
- PIN de 4 dígitos (no passwords)
- Foto obligatoria en onboarding
- Audit trail completo en pagos
- RLS en Supabase para multi-tenancy

---

## 🎯 Próximo Paso (Hoy)

### **PHASE 4: SETUP DE PROYECTO**

Necesito tu confirmación:

1. ✅ ¿Arquitectura está correcta? (10 tablas, servicios, flujos)
2. ✅ ¿Roles y permisos están claros? (tesorero, vocal, vecino, super user)
3. ✅ ¿Funcionalidades son las correctas? (acuse, tarifa, avisos, clasificación)

**SI CONFIRMAS**, comenzamos hoy con:
- Setup Flutter project en VS Code
- Setup Supabase project
- Crear todas las tablas
- Configurar RLS
- Estructura de carpetas
- Primeras pantallas (splash, login, register)

¿Confirmamos y empezamos?

---

*Documento generado: 26/06/2026*  
*Sesión: Análisis + Refinamiento con observaciones*  
*Siguiente: Setup Proyecto (cuando confirmes)*
