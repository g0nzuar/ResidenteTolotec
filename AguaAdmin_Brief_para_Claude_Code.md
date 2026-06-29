# AguaAdmin — Brief completo para desarrollo de app
> Documento de contexto para sesión de construcción con Claude Code.
> El desarrollador debe leer este documento completo antes de escribir una sola línea de código.

---

## ¿Qué es AguaAdmin?

Una aplicación móvil y web diseñada exclusivamente para **comités autónomos de agua potable** en México — los grupos de vecinos elegidos en asamblea que administran el suministro de agua en colonias, comunidades rurales y zonas semiurbanas que no dependen de un organismo municipal.

**No es para:**
- Organismos municipales de agua (CAEM, SACMEX, JCAS, etc.) — esos tienen software empresarial propio.
- Condominios o fraccionamientos privados — para eso existe Residio.com.mx.
- Usuarios finales que quieren pagar su recibo — eso es secundario.

**Sí es para:**
- El tesorero de un comité de 80-400 casas que hoy lleva sus cuentas en un cuaderno.
- El presidente del comité que necesita mostrar transparencia en asamblea.
- Los vocales que quieren saber quién debe y quién no.

---

## El problema que resuelve (en palabras del usuario)

> *"Cobro casa por casa, a veces la gente no está, a veces dice que ya pagó y yo no tengo cómo comprobar. Al final del mes no sé bien cuánto entró, quién debe y cuánto. Y en la asamblea me preguntan y no sé bien qué decir."*
> — Tesorero típico, colonia periurbana, Estado de México.

**Los tres dolores principales, en orden de urgencia:**

1. **No saber quién debe.** Listas en papel que se pierden, tachaduras, olvidos. A fin de mes no hay claridad sobre morosos.
2. **No poder rendir cuentas.** La asamblea pregunta cuánto hay en caja, en qué se gastó, quiénes no han pagado. El tesorero no tiene un reporte limpio.
3. **No poder cobrar de forma ordenada.** Ir casa por casa, emitir recibos a mano, no tener copia, que el vecino diga "no vine a la junta" cuando ya pagó hace dos semanas.

---

## Contexto de mercado (para entender la dimensión)

- En el **Estado de México** existen más de **600 comités autónomos de agua**; solo en Toluca operan 34, cubriendo a más de 200,000 habitantes.
- A nivel nacional se estima entre **12,000 y 15,000 comités** en condición similar.
- Ninguna app en México está diseñada específicamente para ellos.
- El competidor más cercano (Residio) cuesta más, es más complejo, y está pensado para condominios — no para una colonia popular con agua de pozo comunitario.

---

## Usuario principal — perfil detallado

### Tesorero / Secretario del comité ← cliente que paga y decide

| Atributo | Descripción |
|---|---|
| Edad típica | 40–65 años |
| Dispositivo | Android de gama media-baja (Samsung básico, Moto G, etc.) |
| Conectividad | 3G o WiFi de casa, no siempre estable |
| Apps que usa | WhatsApp (diario), Facebook, a veces pagos con OXXO Pay |
| Nivel técnico | Sabe usar WhatsApp con fluidez. No sabe qué es una hoja de cálculo. |
| Motivación | Quiere hacer bien su trabajo sin tanto lío. Teme cometer errores y que la asamblea lo cuestione. |
| Dolor emocional | Inseguridad: "Si me equivoco con los números van a pensar que robé." |
| Frecuencia de uso | 2-4 veces por semana durante la semana de cobros, 1-2 veces al mes el resto. |

### Presidente del comité ← influye en la decisión, no paga directamente

Quiere ver reportes. No quiere configurar nada. Le importa la transparencia ante los vecinos.

### Vocales ← usuarios secundarios ocasionales

Apoyan en cobros. Solo necesitan registrar un pago cuando van a casa del vecino.

---

## ⭐ FACTORES CRÍTICOS DE DESCARGA Y ADOPCIÓN
### (Estos son los más importantes — priorizarlos sobre cualquier feature)

### 1. Prueba gratuita real sin tarjeta de crédito
El tesorero no va a pagar sin probar. Y no confía en poner su tarjeta en una app que no conoce. La versión gratuita debe ser funcional, no una trampa de "solo puedes ver 3 cosas". Propuesta: gratis hasta 30 tomas (casas). La mayoría de comités pequeños estarán en ese rango — esto genera adopción masiva antes de monetizar.

### 2. Onboarding en menos de 5 minutos
Si en los primeros 5 minutos el tesorero no logró registrar a un vecino y ver cómo se vería su recibo, la app ya se desinstalará. El flujo de primera experiencia debe llevar al tesorero a su primer "a-ha moment" en menos de 5 pasos: registro → nombre del comité → agrega 3 vecinos de ejemplo → genera un recibo → lo comparte por WhatsApp. Eso es todo lo que necesita ver para enamorarse de la app.

### 3. WhatsApp como canal central, no el correo electrónico
En este segmento nadie usa correo electrónico. El tesorero tiene WhatsApp y lo revisa 40 veces al día. Los recibos deben poder enviarse directamente a WhatsApp del vecino con un toque. Las notificaciones de morosos deben generar un mensaje prediseñado que el tesorero solo toca "enviar". No debe haber ni un flujo que dependa de correo electrónico.

### 4. Funciona con mala conexión
La app debe cargar la lista de vecinos aunque no haya señal. El registro de pagos debe poder hacerse offline y sincronizar cuando haya conexión. El tesorero no puede quedarse sin poder registrar un pago porque "no carga".

### 5. Lenguaje completamente humano — cero tecnicismos
Nada de "módulo", "padrón digital", "sincronización", "dashboard". En su lugar: "tus vecinos", "quién debe", "estado de cuenta", "reportes para la asamblea". La interfaz debe hablarle como le hablaría un vecino de confianza, no como un sistema de gobierno.

---

## ⭐ FACTORES CRÍTICOS DE CONFIABILIDAD
### (Lo que hace que el tesorero decida pagar mes a mes y no desinstalar)

### 1. La app NO toca el dinero
Este es el punto más importante de confianza. La app registra pagos, genera recibos y muestra quién debe — pero el dinero lo sigue manejando el tesorero como siempre (efectivo, transferencia directa). La app no es una pasarela de pagos entre el vecino y el comité. Eso elimina cualquier desconfianza sobre "a dónde va mi dinero" y simplifica el modelo legal enormemente.

*En fase avanzada se puede agregar cobro digital opcional — pero no en versión 1.*

### 2. Exportación total de datos siempre disponible
El tesorero debe poder descargar toda su información en Excel en cualquier momento, sin restricciones. Esto transmite: "tus datos son tuyos, no los tenemos secuestrados". Es una señal de confianza que muy pocas apps dan.

### 3. Transparencia en quién somos
La app debe tener: nombre del desarrollador/empresa, teléfono de soporte por WhatsApp (no correo, no formulario), aviso de privacidad en lenguaje simple, y explicación clara de qué datos se guardan y para qué. El tesorero no va a leer el aviso de privacidad, pero saber que existe y que hay un teléfono al que llamar si algo sale mal es fundamental.

### 4. Respaldo y recuperación de datos
Si el tesorero cambia de teléfono o lo pierde, debe poder recuperar todo desde su cuenta. Debe explicarse esto claramente en el onboarding: "Tus datos están seguros en la nube. Si cambias de celular, todo sigue aquí."

### 5. Historial inmutable de pagos
Cada pago registrado debe tener fecha, hora, quién lo registró y no poder borrarse sin dejar rastro (solo "anular con nota"). Esto protege al tesorero de acusaciones de manipulación de datos. Es una función de integridad pero también de tranquilidad emocional.

---

## ⭐ FACTORES CRÍTICOS DE UTILIDAD DIARIA
### (Lo que hace que la app sea indispensable, no opcional)

### 1. Vista rápida de "quién debe este mes"
La pantalla de inicio debe mostrar, sin tocar nada: cuántas tomas han pagado este mes, cuántas no, y cuánto dinero se ha recolectado. En 3 segundos el tesorero sabe el estado del comité.

### 2. Registro de pago en 10 segundos
Buscar al vecino (por nombre o número de toma) → tocar "registrar pago" → confirmar. Listo. El recibo se genera automáticamente. No debe haber más pasos que esos.

### 3. Envío masivo de recordatorios a morosos
Un solo botón que genere y envíe un mensaje de WhatsApp a todos los vecinos que no han pagado, con su nombre, monto y cuenta bancaria del comité. El tesorero no escribe nada — solo revisa y envía.

### 4. Reporte para la asamblea listo en un toque
Un PDF descargable que muestra: total recaudado, total de gastos, saldo disponible, lista de morosos, movimientos del mes. Formato limpio, con nombre del comité y fecha. El tesorero lo comparte en la asamblea desde su teléfono o lo imprime.

### 5. Registro de gastos del comité
No solo ingresos. El comité gasta: cloro, electricidad de la bomba, mantenimiento de tubería, pago al fontanero. Esos gastos deben registrarse también para que el reporte de asamblea sea completo.

---

## Estructura de la app — pantallas principales

### Para el tesorero (administrador)

```
INICIO
├── Resumen del mes (cobrado, pendiente, saldo)
├── Acceso rápido: Registrar pago / Ver morosos / Reportes

VECINOS
├── Lista completa de tomas (número de toma, nombre, dirección)
├── Agregar nuevo vecino
├── Historial de pagos por vecino
└── Estado de cuenta individual

COBROS
├── Marcar pago recibido
├── Generar recibo (PDF o WhatsApp)
├── Enviar recordatorio a morosos
└── Historial de cobros del mes

GASTOS
├── Registrar gasto del comité
└── Historial de gastos

REPORTES
├── Reporte mensual (para asamblea)
├── Estado general del comité
└── Exportar a Excel / PDF

CONFIGURACIÓN
├── Datos del comité (nombre, dirección, tarifa, cuenta bancaria)
├── Agregar vocales (usuarios secundarios)
├── Gestión de suscripción
└── Exportar todos mis datos
```

### Para el vecino (usuario final) — versión simplificada
```
MI CUENTA
├── Ver mis pagos del año
├── Descargar recibo del mes actual
└── Contactar al comité
```

---

## Lo que NO debe tener la versión 1.0
### (Anti-features — añadir estas cosas hundiría el proyecto)

- ❌ Sistema de cobro en línea integrado (cobro de cuotas por la app) — demasiado complejo legalmente y genera desconfianza
- ❌ Chat interno entre vecinos — no es el propósito; WhatsApp ya lo hace
- ❌ Mapa de fugas o reporte de infraestructura — es para una v2
- ❌ Login con Facebook o Google — el tesorero no sabe sincronizar cuentas; usar email/contraseña simple
- ❌ Notificaciones push para vecinos sobre pagos automáticos — complejidad innecesaria en v1
- ❌ Múltiples idiomas — solo español mexicano
- ❌ Módulo de votaciones o asambleas virtuales — eso es para condominios; no es el perfil del usuario

---

## Modelo de negocio

| Plan | Precio MXN/mes | Límite de tomas | Para quién |
|---|---|---|---|
| Gratuito | $0 | Hasta 30 tomas | Comités pequeños; también sirve para que prueben sin compromiso |
| Básico | $299 | Hasta 150 tomas | La mayoría de comités urbanos y semiurbanos |
| Estándar | $399 | Hasta 400 tomas | Comités grandes |
| Completo | $499 | Ilimitado + vocales ilimitados + exportaciones avanzadas | Comités con varios fraccionamientos o colonias |

**Modelo de pago sugerido:** tarjeta / transferencia / OXXO Pay (este último es crítico — muchos tesoreros no tienen tarjeta de crédito pero sí van al OXXO).

---

## Estrategia de adquisición de usuarios (contexto para el equipo)

El tesorero del comité no busca "app para comités de agua" en Google. Se mueve en:
- **Facebook**: grupos de colonos, presidentes de colonia, grupos municipales
- **WhatsApp**: grupos de vecinos, de delegados municipales
- **Boca a boca**: si un comité usa la app, el tesorero de la colonia de al lado lo verá en el recibo que le llegue por WhatsApp

Por eso, el mecanismo viral más poderoso de la app no es publicidad — es el **recibo**. Cada recibo generado por la app que se comparte por WhatsApp tiene que incluir el logo de AguaAdmin y una leyenda pequeña al pie como "Recibo generado con AguaAdmin — aguaadmin.mx". Eso hace que cada recibo sea publicidad orgánica ante todos los vecinos que lo reciben.

---

## Diseño — principios no negociables

1. **Texto grande.** El usuario puede tener 55+ años. Los botones y textos deben ser accesibles sin gafas.
2. **Pocos pasos por tarea.** Ninguna tarea debe requerir más de 3 toques para completarse.
3. **Colores claros y de alta confianza.** Azul marino o verde agua como primario — transmiten seriedad y agua. Nada de colores neón o gradientes complejos.
4. **Sin tutoriales en video ni PDF.** El onboarding debe ser tan intuitivo que no necesite manual. Si algo necesita explicación, es que está mal diseñado.
5. **Primero Android.** El 80%+ de este segmento usa Android. iOS es secundario. Debe funcionar perfecto en dispositivos con 3-4 años de antigüedad.
6. **Modo sin conexión.** Las pantallas de consulta (lista de vecinos, quién debe) deben cargarse aunque no haya internet.

---

## Consideraciones técnicas sugeridas al desarrollador
*(No prescriptivas — el desarrollador decide la implementación)*

- La app debe estar disponible como **Progressive Web App (PWA)** además de app nativa, para que el tesorero pueda usarla también desde su computadora si tiene una.
- Los recibos generados deben ser **PDFs simples y bien formateados**, no capturas de pantalla.
- La integración con WhatsApp se puede hacer vía **wa.me links** con el mensaje prediseñado — no requiere API de WhatsApp Business en v1.
- La base de datos debe permitir que un usuario (tesorero) maneje **múltiples comités** — hay tesoreros que administran dos colonias.
- El sistema de roles debe tener al menos: **Administrador** (tesorero), **Vocal** (puede registrar pagos pero no borrar ni ver finanzas completas), y futuro **Vecino** (solo ve su cuenta).

---

## Resumen de lo más importante

Si solo hubiera que retener 5 cosas de este documento:

1. **El cliente es el tesorero, no el vecino.** Todo se diseña para hacer su trabajo más fácil y hacerlo ver bien en la asamblea.
2. **La app no toca el dinero.** Solo registra y reporta. Eso la hace simple, legal y confiable.
3. **WhatsApp es el canal, no el correo.** Todos los flujos de notificación deben funcionar vía WhatsApp.
4. **El recibo es el arma de marketing.** Cada recibo generado con el logo de AguaAdmin es un anuncio gratuito ante todos los vecinos de esa colonia.
5. **Simplicidad brutal.** Si el tesorero no puede hacer la tarea principal en 3 toques, está mal diseñado.

---

*Documento generado como brief de producto para el desarrollo de AguaAdmin.*
*Desarrollado en sesión con Claude (Anthropic) — Junio 2026.*
*Uso exclusivo interno — Proyecto personal de José.*
