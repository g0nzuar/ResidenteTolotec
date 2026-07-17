# Inquilino Tolotec — Brief de producto
> Documento de contexto para desarrollo con Claude Code. Sustituye al brief de AguaAdmin
> (la app original de la que este código fue adaptado). Léelo completo antes de
> implementar features de producto.
> Decisiones confirmadas con José el 2026-07-04.

---

## ¿Qué es Inquilino Tolotec?

Una aplicación móvil (Android primero; luego iOS y Web PWA) para **administradores de
inmuebles en renta en México** — el casero o arrendador que administra una o varias
propiedades (cuartos, departamentos, casas, locales) y hoy lleva el control de cobros
en un cuaderno, en la memoria o en chats de WhatsApp.

La app **registra y reporta pagos de renta; nunca toca dinero**. No es pasarela de
pagos — esto es una decisión de producto fija heredada de AguaAdmin, no una limitación
temporal.

**No es para:**
- Inmobiliarias grandes o property management corporativo con ERP.
- Publicar o buscar propiedades en renta (no es marketplace).
- Cobrar la renta en línea (la app no procesa dinero).

**Sí es para:**
- El administrador con 1 a 50 unidades que cobra en efectivo o transferencia y quiere
  saber quién debe, dar recibos formales y tener el balance de cada inmueble.
- Su auxiliar de confianza (el encargado del edificio) que registra pagos.
- El habitante (inquilino) que quiere su recibo, su estado de cuenta y avisar de
  desperfectos.

---

## El problema que resuelve

1. **No saber quién debe y cuánto.** Cada habitante paga distinto monto con distinta
   periodicidad (semanal, quincenal, mensual…). Sin sistema, los atrasos se pierden.
2. **Recibos a mano o inexistentes.** Disputas de "yo ya pagué" sin forma de comprobar.
3. **Sin balance por propiedad.** El administrador no sabe si un inmueble le deja o le
   cuesta: los gastos (mantenimiento, agua, luz, predial) y las percepciones no están
   agrupados por inmueble.
4. **Olvidos de cobro.** Nadie le recuerda al habitante que la renta vence, ni al
   administrador que le toca cobrar.

---

## Roles

| Rol en la app | Rol interno (código/BD) | Descripción |
|---|---|---|
| **Administrador** | `admin` (ex-Tesorero) | Cliente que paga y decide. Dueño/gestor de **N inmuebles** (relación 1:N). Ve y edita todo lo suyo. |
| **Auxiliar** | `vocal` (ex-Vocal) | Asignado a **UN inmueble**. Registra pagos y ve avisos. NO ve reportes financieros ni gestión. |
| **Habitante** | `member` (ex-Vecino) | **Una cuenta = un inmueble.** Ve su estado de cuenta, pagos, recibos (con acuse), avisos y su contrato; reporta desperfectos. Entra SOLO por invitación del administrador — la función de "buscar y seguir" queda **inactiva**. |
| **Superadmin** | `is_super_user` (José) | Acceso global: auditoría, verificación de INE e inmuebles, textos legales, único que borra inmuebles. |

---

## Modelo de dominio (cambios respecto a AguaAdmin)

- **Comité → Inmueble.** La entidad central es la propiedad en renta. Relación
  **1 administrador : N inmuebles** (se elimina el 1:1 tesorero-comité).
- **Vecino → Habitante.** 1 inmueble : N habitantes; una cuenta de habitante se liga a
  **un solo inmueble** (se restringe la multi-membresía que tenía el vecino).
- **La cuota ya no es del inmueble: es de cada habitante.** Al dar de alta (o editar) a
  un habitante, el administrador define:
  - **Monto** de la renta.
  - **Periodicidad**: Diaria, Semanal, Quincenal, Mensual, Bimestral, Semestral o Anual.
  - **Día/fecha de pago** (ej. "cada día 5 del mes", "cada viernes"); el sistema calcula
    los siguientes vencimientos automáticamente.
  - **Fecha de fin opcional** (ej. fin de contrato): al llegar, dejan de generarse
    recordatorios. Marcar al habitante como inactivo también detiene el ciclo.
  - Los cambios de cuota quedan en historial (audit trail) y notifican al habitante.
- **Recordatorios de vencimiento (feature nueva clave).** Cuando la fecha de pago está
  próxima, se notifica (push + campana) **al administrador Y al habitante**. El
  parámetro "recordar X días antes" es **global por administrador** (un solo valor para
  todos sus inmuebles, default 3 días). Para periodicidad **Diaria** no aplica el "X
  días antes": el aviso llega **el mismo día** del vencimiento.
- **Contrato firmado por habitante (feature nueva).** El administrador sube una o
  varias **imágenes** del contrato firmado (almacenamiento privado, análogo al flujo
  de INE); el habitante puede **consultarlo** desde su perfil. Hay un contrato por
  habitante. No es firma electrónica: es la foto del papel firmado.
- **Gastos y percepciones agrupados por inmueble.** Los reportes muestran el **balance
  de cada inmueble** (ingresos vs gastos). El administrador tiene un listado de sus
  inmuebles y cambia entre ellos.

## Funcionalidad heredada de AguaAdmin (se conserva TODA)

- Registrar pago en ~10 segundos → recibo automático + compartir por WhatsApp + PDF.
- Recibos con **acuse recibido** del habitante (notifica al emisor).
- Clasificación PAGADOS | MOROSOS con etiqueta de periodos vencidos.
- **Avisos** por inmueble con acuses de lectura ("quién lo vio").
- **Reporte de desperfectos** (ex "anomalías"): el habitante reporta una fuga/falla →
  notifica a administrador/auxiliar → se atiende (encaja natural en rentas).
- **Reuniones** con registro de asistencia.
- Gastos (CRUD) y **reportes con export PDF** — ahora por inmueble.
- Anulación de pagos con motivo (audit trail inmutable; nunca se borra).
- Verificación de **INE** del staff por el Superadmin + sello de **inmueble verificado**.
- Alta de habitantes con o sin cuenta de app; invitación con contraseña temporal y
  ficha PDF por WhatsApp; autovinculación por correo.
- Offline-first (caché + cola de sync), push FCM, realtime con app abierta,
  desbloqueo con huella/PIN, recuperación de contraseña con código de 6 dígitos.
- Derechos ARCO: exportar mis datos (PDF) y eliminar mi cuenta (anonimización).
- Aviso de privacidad / términos / contrato de servicio editables por el Superadmin.

---

## Factores críticos (heredados — siguen siendo ley)

1. **La app NO toca el dinero.** Registra pagos que el administrador ya cobró
   (efectivo/transferencia). Cero pasarela de pagos.
2. **WhatsApp como canal, no el correo.** Recibos, recordatorios manuales e
   invitaciones van por links `wa.me` con mensaje prearmado.
3. **Funciona con mala conexión.** Consultas y registro de pagos operan offline y
   sincronizan al recuperar señal. Android gama media-baja de 3-4 años.
4. **Lenguaje 100% humano en español mexicano.** Nada de "módulo", "dashboard",
   "sincronización". Sí: "tus habitantes", "quién debe", "estado de cuenta", "tus
   inmuebles". Solo español.
5. **El recibo es marketing.** Pie de cada PDF: "Recibo generado con Inquilino
   TOLOTEC — inquilino.tolotec.com". Es el mecanismo viral: cada recibo compartido
   por WhatsApp es publicidad ante otros arrendadores.
6. **Onboarding < 5 minutos** y ninguna tarea principal en más de 3 toques.
7. **Historial inmutable** de pagos y cambios de cuota (protege al administrador de
   acusaciones y disputas).

---

## Estructura de pantallas (adaptación por rol)

### Administrador
```
INICIO      → resumen del inmueble activo (cobrado, al corriente, deben) + campana +
              badge de desperfectos + próximos vencimientos
MIS INMUEBLES → listado de inmuebles dados de alta + crear inmueble + cambiar activo
HABITANTES  → por inmueble: PAGADOS | MOROSOS + búsqueda + agregar habitante
              (alta define: datos, cuota, periodicidad, día de pago, fecha fin,
              contrato en imagen, cuenta de app opcional)
COBROS      → registrar pago ~10s → recibo → WhatsApp/PDF; anular con motivo
GASTOS      → por inmueble (CRUD)
REPORTES    → balance por inmueble (percepciones vs gastos) + export PDF
AVISOS / DESPERFECTOS / REUNIONES → por inmueble
CONFIGURACIÓN → datos del inmueble, "recordar X días antes" (global), mis datos,
              seguridad (huella/PIN), privacidad (ARCO)
```

### Auxiliar
Su inmueble asignado: registrar pagos, ver avisos, desperfectos. Sin finanzas.

### Habitante
Estado de cuenta (cuota, periodicidad, **próximo vencimiento**), mis pagos con recibos
y acuse, avisos, reportar desperfecto, **mi contrato**, mi perfil. **Sin** "buscar
inmuebles".

### Superadmin
Panel global, inmuebles (verificar/suspender/borrar), auditoría de pagos, revisión de
INE, textos legales, administración de cuentas.

---

## Lo que NO debe tener la v1 (anti-features)

- ❌ Cobro en línea / pasarela de pagos.
- ❌ Marketplace o publicación de propiedades en renta.
- ❌ Buscar y seguir inmuebles (existía para comités; queda inactiva).
- ❌ Firma electrónica de contratos (el contrato es imagen del papel firmado).
- ❌ Chat interno — WhatsApp ya lo hace.
- ❌ Login social (Google/Facebook) — correo + contraseña, con huella/PIN encima.
- ❌ Múltiples idiomas — solo español mexicano.
- ❌ Votaciones / asambleas virtuales.

---

## Modelo de negocio

Planes por **número total de habitantes administrados** (suma de todos los inmuebles
del administrador):

| Plan | Límite de habitantes | Precio |
|---|---|---|
| Gratuito | Hasta 30 | $0 |
| De pago (2-3 niveles) | Por volumen | Por definir (referencia AguaAdmin: $299/$399/$499 MXN/mes) |

Pago sugerido: OXXO Pay / transferencia / tarjeta. La prueba gratuita es real, sin
tarjeta.

---

## Diseño — principios no negociables (heredados)

1. Texto y botones grandes (usuarios 40-65+ años).
2. Máximo 3 toques por tarea principal.
3. Azul marino / verde agua como primario (`Color(0xFF0F766E)`). Nada de neón.
4. Sin tutoriales: si necesita manual, está mal diseñado.
5. Android primero; perfecto en dispositivos de 3-4 años.
6. Modo sin conexión en consultas y registro de pagos.

---

## Identidad técnica

- **Nombre:** Inquilino TOLOTEC (centralizado en `lib/core/app_info.dart`).
- **Dominio:** inquilino.tolotec.com.
- **applicationId Android:** `inquilino.tolotec.android` (nuevo proyecto Firebase).
- **Backend:** proyecto Supabase **NUEVO** (el actual del código es el de producción
  de El Agua — no tocarlo). Ver plan de adaptación en CLAUDE.md.
- El código interno conserva los nombres de AguaAdmin (`Committee`, `Member`, `vocal`);
  el mapeo conceptual vive en el glosario de CLAUDE.md.

---

*Brief de producto de Inquilino Tolotec — adaptación del código de AguaAdmin/"El Agua".*
*Proyecto personal de José. Julio 2026.*
