# Prompt para Stitch — Mejoras de interfaz de Residente TOLOTEC

> Sucesor de [PROMPT_DISENO_UI.md](PROMPT_DISENO_UI.md) (que era de AguaAdmin, la marca vieja).
> Actualizado 2026-07-09 tras la iteración de navegación ([MejorasNavegacion.txt](MejorasNavegacion.txt)):
> la app ahora se llama **Residente TOLOTEC**, "habitante" pasó a **"residente"** y el
> Administrador navega con 3 pestañas (Inicio · Administrar · Perfil).
> Stitch funciona mejor de forma iterativa: pega primero el **PROMPT MAESTRO** para crear el
> proyecto con el contexto y el estilo, y después pide las pantallas **una por una** con los
> prompts de la sección "Prompts por pantalla". Cuando exportes los diseños, guárdalos en
> `Stitch/` (carpetas `Modo Diurno` / `Modo Oscuro`, como los anteriores) y pásamelos para
> traducirlos a los widgets Flutter existentes.

---

## PROMPT MAESTRO (pégalo primero, crea el proyecto con esto)

```
Actúa como diseñador de producto UI senior, experto en apps móviles para adultos de 40 a 65+
años con poca experiencia digital. Vamos a MEJORAR la interfaz existente de una app Android
llamada "Residente TOLOTEC". No estamos diseñando desde cero: la app ya funciona y tiene una
identidad definida; quiero rediseños más pulidos, cálidos y claros de sus pantallas actuales.
Diseña mobile-first (390px), estilo Material Design 3.

## QUÉ ES LA APP
Residente TOLOTEC es para ADMINISTRADORES de inmuebles en renta en México (caseros con
varios cuartos, departamentos, casas o locales). La app REGISTRA y REPORTA pagos de renta
ya cobrados en efectivo o transferencia; NUNCA cobra dinero en línea. El canal de
comunicación central es WhatsApp (recibos y recordatorios se comparten por WhatsApp, no por
correo). Funciona sin internet (los pagos se guardan y se envían solos, pero JAMÁS
uses la palabra "sincronizar" en la UI).

Roles:
- ADMINISTRADOR: el cliente que paga. Tiene varios inmuebles, cambia entre ellos, da de
  alta residentes, les asigna cuota de renta (monto + periodicidad + día de pago) y
  habitación, registra pagos (con concepto libre y opción de "pago único" para depósitos o
  penalizaciones), sube el contrato en fotos, ve reportes por inmueble.
- AUXILIAR: ayuda en UN inmueble; solo registra pagos y ve avisos/desperfectos.
- RESIDENTE: el inquilino. Ve su renta, su próximo vencimiento, sus recibos (y confirma
  que los recibió), su contrato, los avisos, y reporta desperfectos.

## NAVEGACIÓN ACTUAL DEL ADMINISTRADOR (respetarla, no inventar otra)
- Barra superior: nombre del inmueble activo como píldora tocable (logo + nombre +
  "Cambiar inmueble"), botón de desperfectos (ícono de herramienta con globito rojo) y
  campana de notificaciones con globito.
- Barra inferior de 3 destinos: INICIO · ADMINISTRAR · PERFIL.
- El Inicio es el centro de mando: resumen del mes con tarjetas TOCABLES (Cobrado este
  mes abre el listado de cobros; "Deben" y "Al corriente" abren el directorio de
  residentes filtrado), botón grande "Registrar pago" y cuadrícula de 4 accesos:
  Residentes · Reportes · Avisos y reuniones · Pagos y gastos.
- ADMINISTRAR agrupa: Mis inmuebles, Datos del inmueble, Habitaciones del inmueble,
  Recordatorios de renta y Solicitudes para unirse.
- PERFIL queda ligero: Mis datos, Seguridad (PIN/huella), manejo de cuenta, cerrar sesión.

## IDENTIDAD VISUAL (CONSERVAR, NO INVENTAR OTRA)
- Marca: logo de un AJOLOTE abrazando una casita; tono amable, confiable, mexicano.
- Modo claro: primario verde agua/teal #0F766E, chips y fondos suaves #E6F4F1, fondo
  general #F7F9FB, tarjetas blancas con esquinas redondeadas (16px) y sombra muy ligera.
- Modo oscuro: primario cian #49D7F4, fondo #121414, superficies #1E2020.
- Verde WhatsApp #22C55E SOLO para los botones "Compartir por WhatsApp".
- Error/adeudo #BA1A1A. Nada de neón ni gradientes complejos.
- Tipografía: Plus Jakarta Sans. Cuerpo ≥18px, títulos ≥24px, botones de 56px de alto,
  áreas táctiles ≥48px. Iconos: Material Symbols (casa, llaves, recibos; nada de agua).

## REGLAS DE LENGUAJE (NO NEGOCIABLES)
- 100% español mexicano, humano. PROHIBIDO: "dashboard", "módulo", "sincronización",
  "gestión", "unidad". SÍ: "Inicio", "Tus residentes", "Tus inmuebles", "Quién debe",
  "Estado de cuenta", "Avisos", "Desperfectos", "Mi renta".
- La palabra para el inquilino es "residente" (nunca "habitante" ni "vecino").
- Datos de ejemplo realistas de rentas en México: nombres mexicanos, rentas de $1,800 a
  $6,500 pesos, periodicidades (semanal, quincenal, mensual), habitaciones tipo "Cuarto 3"
  o "Depto B", inmuebles tipo "Casa Morelos 12" o "Vecindad La Esperanza".
- Máximo 3 toques para cualquier tarea; registrar un pago debe sentirse de ~10 segundos.
- Todo recibo lleva al pie, en letra pequeña: "Recibo generado con Residente TOLOTEC —
  inquilino.tolotec.com".

## QUÉ BUSCO EN LAS MEJORAS (aplica a toda pantalla que te pida)
1. Jerarquía más clara: UNA cosa importante por pantalla; lo demás subordinado.
2. Estados visibles: siempre diseña vacío, con datos y de éxito/error cuando aplique.
3. Números grandes y legibles para dinero y fechas (los usuarios revisan "cuánto" y
   "cuándo" antes que nada).
4. Etiquetas de estado con color + texto (nunca solo color): "Al corriente" verde,
   "Debe $3,000" rojo, "Vence en 3 días" ámbar.
5. Sensación cálida y de confianza (es la renta de la casa de alguien), sin perder el
   aire profesional: el administrador enseña estos recibos y reportes a sus inquilinos.

Empieza solo confirmando el sistema de diseño (paleta, tipografía, componentes base:
botón primario, tarjeta, chip de estado, barra de navegación inferior de 3 destinos).
Las pantallas te las iré pidiendo una por una.
```

---

## Prompts por pantalla (pégalos de uno en uno, en este orden sugerido)

Cada uno describe lo que la pantalla YA tiene en Flutter y qué mejorar. Pide primero el
modo claro; al aprobarlo, pide "esta misma pantalla en modo oscuro".

### 1. Inicio del Administrador
```
PANTALLA: Inicio del Administrador. Hoy muestra: selector del inmueble activo arriba
(píldora con logo, nombre y "Cambiar inmueble"), resumen del mes con tarjetas TOCABLES
(la grande "Cobrado este mes" con cifra enorme abre el listado de cobros; las dos chicas
"Al corriente" y "Deben" abren el directorio de residentes filtrado), botón primario
"Registrar pago", cuadrícula de 4 accesos (Residentes, Reportes, Avisos y reuniones,
Pagos y gastos) y avisos recientes. MEJORAS: haz protagonista el dinero del mes; deja
claro con un chevron o pista visual que las 3 tarjetas se pueden tocar ("toca para ver
el detalle"); accesos de la cuadrícula como botones grandes con icono (people,
auto_graph, event_note, paid). Barra inferior: Inicio · Administrar · Perfil.
```

### 2. Residentes (directorio de todos los inmuebles)
```
PANTALLA: Residentes. Es el directorio GLOBAL: junta a los residentes de TODOS los
inmuebles del administrador. Hoy tiene: buscador por nombre, dos filtros (por inmueble y
por estado Deben/Al corriente/Todos), y cada tarjeta muestra número, nombre, inmueble al
que pertenece y una etiqueta pill de estado (roja "Debe" / verde "Al corriente"); botón
flotante "Agregar residente". MEJORAS: tarjetas más escaneables (nombre grande, debajo
el inmueble y habitación "Casa Morelos 12 · Cuarto 3", a la derecha la etiqueta de estado
con monto si debe); filtros como chips claros arriba; estado vacío amable ("No hay
residentes con esos filtros"). Diseña también el estado vacío.
```

### 3. Ficha del residente (estado de cuenta)
```
PANTALLA: Ficha del residente. Hoy amontona mucho: datos personales, tarjeta de cuota de
renta (monto, periodicidad, próximo vencimiento, fin de contrato), habitación asignada
(fila con nombre y botón Asignar/Cambiar), contrato (fotos), historial de pagos, y
acciones (registrar pago, compartir estado de cuenta por WhatsApp). MEJORAS: reorganiza
en bloques claros con el adeudo/estado ARRIBA como héroe ("Al corriente" o "Debe $7,000
— 2 meses"); luego tarjeta "Su renta" (monto grande, periodicidad, próximo vencimiento);
luego accesos a "Su contrato" y "Su habitación"; el historial de pagos al final como
lista simple con fecha, concepto y monto. Botón primario fijo abajo: "Registrar pago".
```

### 4. Registrar pago
```
PANTALLA: Registrar pago. Hoy: monto gigante prellenado con la cuota del residente
(editable), debajo una píldora TOCABLE con la periodicidad que describe el cobro ("Renta
mensual", "Renta quincenal"... o "Pago único" para depósitos y penalizaciones — elegirla
NO cambia la cuota del residente, solo describe este cobro), campo "Concepto" de texto
libre (ej. "Renta de junio", "Depósito"), dos botones grandes tipo tarjeta para
Efectivo/Transferencia, comentarios opcionales y botón "Confirmar pago" de 56px.
MEJORAS: que se sienta de 10 segundos; la píldora de periodicidad debe verse tocable
(chevron); al elegir "Pago único" muestra una nota tranquila ("No baja el adeudo de
renta"). Diseña también la hoja inferior para elegir periodicidad/pago único y la
pantalla de ÉXITO: palomita grande, "Pago registrado", resumen con concepto, y botón
verde "Compartir recibo por WhatsApp" + secundario "Listo".
```

### 5. Recibo
```
PANTALLA: Recibo de pago. Hoy: quién lo emitió, residente, monto, concepto, forma de
pago, fecha y hora, folio, estado de acuse ("El residente confirmó que lo recibió"), y el
pie "Recibo generado con Residente TOLOTEC — inquilino.tolotec.com". MEJORAS: dale
formato de recibo formal pero cálido (encabezado con logo del ajolote y nombre del
inmueble, monto como protagonista, concepto visible, línea punteada separadora), etiqueta
visible de acuse, y botón verde "Compartir por WhatsApp". Si el pago fue anulado, versión
con sello "ANULADO" y el motivo.
```

### 6. Administrar (pestaña nueva)
```
PANTALLA: Administrar. Es la pestaña central de la barra inferior: una lista agrupada en
tarjeta con 5 filas: "Mis inmuebles" (icono add_home_work, "Cambiar de inmueble o crear
otro"), "Datos del inmueble" (icono villa), "Habitaciones del inmueble" ("Unidades para
asignar a tus residentes"), "Recordatorios de renta" ("Con cuántos días de anticipación
avisar el vencimiento") y "Solicitudes para unirse". MEJORAS: encabezado claro
("Administrar — Todo lo de tus inmuebles en un solo lugar"), filas de 2 líneas con
iconos consistentes y chevron, táctiles y aireadas para dedos grandes.
```

### 7. Pagos y gastos
```
PANTALLA: Pagos y gastos del inmueble activo. Hoy: tres chips de resumen arriba (Entró
verde, Salió rojo, Queda teal) y una sola lista cronológica de movimientos: cobros
(flecha entrante verde, nombre del residente, concepto y fecha, monto +$) y gastos
(flecha saliente roja, descripción, categoría y fecha, monto −$). MEJORAS: resumen
protagonista y legible; diferencia clarísima entre lo que entró y lo que salió (color +
signo + icono, nunca solo color); estado vacío ("Aún no hay pagos ni gastos en este
inmueble"). Diseña con datos y vacío.
```

### 8. Avisos y reuniones
```
PANTALLA: Avisos y reuniones, con dos filtros arriba tipo segmented button: AVISOS |
REUNIONES. En Avisos: lista de avisos a los residentes con etiqueta "Importante" cuando
aplica y acuses de lectura ("Lo han visto 5 de 8"); botón flotante "Nuevo aviso". En
Reuniones: lista de reuniones convocadas (motivo, lugar, fecha y hora, asistencia);
botón flotante "Nueva reunión". MEJORAS: en avisos, diferencia clara entre importantes
(banda de color) y normales; en reuniones, la fecha grande y legible. Diseña ambos
segmentos con su estado vacío.
```

### 9. Mis inmuebles
```
PANTALLA: Mis inmuebles. Hoy: lista de inmuebles del administrador con nombre, dirección
corta y cuántos residentes tiene; permite cambiar el inmueble activo, crear uno nuevo y
eliminar/archivar. MEJORAS: tarjeta por inmueble con icono de casa, nombre grande,
"8 residentes · 3 deben", y una marca clara de cuál es el activo ("Estás viendo este");
tocar = cambiar de inmueble; botón "Agregar inmueble". Estado vacío para el primer uso.
```

### 10. Habitaciones del inmueble
```
PANTALLA: Habitaciones. Hoy: lista simple de las habitaciones del inmueble (ej. "Cuarto 1",
"Depto B"), con quién la ocupa si está asignada, agregar y borrar. MEJORAS: lista de dos
líneas (nombre de la habitación + "Ocupada por María Torres" o "Libre" en verde/gris),
campo rápido para agregar varias seguidas, y estado vacío que explique para qué sirven
("Crea la lista de cuartos o departamentos y asígnalos a tus residentes").
```

### 11. Reportes
```
PANTALLA: Reportes (por inmueble). Hoy: tarjeta de filtros arriba (selector de periodo:
Este mes / Últimos 3 meses / Este año / Todo el historial; y chips para incluir Rentas
cobradas y/o Gastos), tarjeta de saldo, desglose (cobrado, gastos, residentes con
adeudo), balance por inmueble cuando hay varios, y botón "Descargar PDF". MEJORAS:
cifras grandes con signos claros (+ verde cobrado, − rojo gastos, = saldo), los filtros
compactos pero obvios de tocar, comparación simple con el periodo anterior ("$2,000 más
que en junio"), y botones "Descargar PDF" y "Compartir por WhatsApp". Lenguaje humano:
"Lo que entró", "Lo que gastaste", "Te queda".
```

### 12. Inicio del Residente
```
PANTALLA: Inicio del Residente (inquilino). Hoy: tarjeta "Mi renta" (monto, periodicidad,
próximo vencimiento, fin de contrato), acceso a "Mi contrato", su estado de cuenta, avisos
del administrador y botón "Reportar desperfecto". MEJORAS: héroe con su estado ("Estás al
corriente" verde o "Debes $3,500" rojo) y debajo "Tu próxima renta vence el 15 de julio";
tarjetas de acceso a Mis recibos, Mi contrato y Avisos; botón visible "Reportar
desperfecto" (foto + descripción). Navegación inferior: Inicio, Mis pagos, Avisos, Perfil.
```

### 13. Desperfectos
```
PANTALLA: Desperfectos (la abre el administrador desde el botón de herramienta de la
barra superior). Lista de reportes de los residentes con foto, estado (Nuevo / En
atención / Resuelto) y detalle. MEJORAS: la foto como miniatura grande y el estado como
chip de color con texto; acción clara para contactar al residente por WhatsApp. Diseña
con datos y estado vacío.
```

### 14. Banner de solo lectura (cuenta suspendida)
```
COMPONENTE: banner persistente de solo lectura. Cuando la cuenta del administrador está
suspendida (por ejemplo al terminar su prueba gratuita), toda su información se puede VER
pero no se puede registrar nada nuevo, ni por él ni por sus auxiliares o residentes.
Diseña el banner (ámbar, arriba de la pantalla, tono tranquilo: "Tu cuenta está pausada.
Puedes consultar todo, pero no registrar. Escríbenos por WhatsApp para reactivarla") y
cómo se ven los botones principales deshabilitados debajo de él, usando el Inicio del
Administrador como ejemplo.
```

---

## Notas para cuando regreses los diseños

- No necesito HTML funcional; uso los diseños como **referencia visual** (colores,
  espaciados, jerarquía, textos) para ajustar los widgets Flutter existentes.
- La fuente, colores y tono ya viven en [lib/core/theme/app_theme.dart](lib/core/theme/app_theme.dart)
  y [lib/core/app_info.dart](lib/core/app_info.dart); cualquier color nuevo que proponga
  Stitch se adapta a esos tokens, no al revés.
- Los textos finales de UI los valida CLAUDE.md ("lenguaje 100% humano"); si Stitch
  escribe algo técnico, se corrige al traducir a Flutter.
- Anti-features: si Stitch propone chat, pagos en línea, buscador de propiedades o firma
  electrónica, se descarta (ver brief).
