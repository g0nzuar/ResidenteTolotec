# Prompt para generar el diseño de interfaz de AguaAdmin

> Copia todo lo que está dentro del bloque de abajo y pégalo en tu herramienta de diseño
> (Stitch, v0, Lovable, o un LLM que genere HTML). Pídele que devuelva **HTML + CSS**.
> Cuando te regrese los HTML, pásamelos y los traduzco a las pantallas Flutter.

---

```
Actúa como diseñador de producto UI senior, experto en apps móviles para personas de
baja alfabetización digital y adultos mayores. Diseña la interfaz completa de una app
llamada AguaAdmin. Entrega el resultado como HTML + Tailwind CSS (vía CDN), mobile-first
(ancho base 390px), responsive, una pantalla por <section> claramente rotulada con un
título visible "PANTALLA: <nombre>". Sin necesidad de JavaScript funcional.

## CONTEXTO DE PRODUCTO
AguaAdmin es una app para TESOREROS de comités autónomos de agua potable en México
(colonias y comunidades que administran su propia agua de pozo; NO son organismos
municipales ni condominios privados). El usuario principal tiene 40–65 años, usa Android
de gama media-baja, revisa WhatsApp todo el día y tiene poca experiencia con apps.
La app REGISTRA y REPORTA pagos; NO cobra dinero en línea (no es pasarela de pago).
Hay cuatro tipos de usuario: Tesorero (dueño), Vocal (ayuda a cobrar), Vecino (paga) y
Super Usuario (administrador global).

## PRINCIPIOS DE DISEÑO (NO NEGOCIABLES)
- 100% en español mexicano, lenguaje humano. NUNCA uses tecnicismos como "módulo",
  "dashboard", "sincronización", "padrón". Usa: "Inicio", "Tus vecinos", "Quién debe",
  "Estado de cuenta", "Reportes para la asamblea", "Avisos".
- Accesibilidad para 55+: tipografía grande (cuerpo ≥17px, títulos ≥22px), botones
  altos (mínimo 56px), alto contraste, áreas táctiles amplias, jerarquía muy clara.
- Máximo 3 toques para cualquier tarea principal. Registrar un pago debe sentirse de
  ~10 segundos.
- Color primario VERDE AGUA #0F766E, con apoyos en azul marino oscuro. Fondos claros
  (#F8FAFC), tarjetas blancas con esquinas redondeadas suaves y sombra ligera. NADA de
  colores neón ni gradientes complejos. Estilo limpio tipo Material Design 3.
- WhatsApp es el canal central: los botones de compartir/enviar son verdes y dicen
  "Compartir por WhatsApp" / "Enviar por WhatsApp". No hay flujos por correo electrónico
  salvo el alta de cuenta.
- Todo recibo debe llevar al pie, en letra pequeña: "Recibo generado con AguaAdmin —
  aguaadmin.mx".
- Usa datos de ejemplo realistas en español: nombres mexicanos, montos en pesos ($150,
  $300), colonias, números de toma. Iconos: Material Symbols.
- Incluye, donde aplique, los tres estados: vacío, con datos y de éxito.

## PANTALLAS A DISEÑAR

### A. Acceso (común)
1. Bienvenida / splash con logo (gota de agua) y eslogan "Gestión sencilla para comités de agua".
2. Registro: correo + contraseña, luego nombre y FOTO de perfil (obligatoria).
3. Inicio de sesión: correo + contraseña, con opción "Entrar con huella" y "Entrar con PIN".
4. Onboarding del tesorero en pasos cortos: crear comité (nombre, colonia, tarifa,
   periodicidad) → agregar primeros vecinos → "¡Listo!".

### B. Tesorero / Admin
5. Inicio: resumen del mes (cobrado, cuántos deben, saldo), avisos recientes y accesos
   rápidos (Registrar pago, Quién debe, Reportes).
6. Tus vecinos: lista con dos pestañas "Deben" y "Al corriente", buscador por nombre o
   número de toma; cada moroso muestra etiqueta "Debe N meses".
7. Estado de cuenta del vecino: datos, adeudo e historial de pagos.
8. Registrar pago: monto prellenado con la tarifa, forma de pago (Efectivo/Transferencia),
   botón grande "Confirmar pago".
9. Pago registrado (éxito): confirmación + botón "Compartir por WhatsApp".
10. Recibo: muestra quién lo emitió (tesorero), monto, periodo, descripción, detalles,
    fecha y hora, y el pie de marca.
11. Gastos del comité: registrar gasto (cloro, luz, mantenimiento, fontanero) e historial.
12. Avisos: crear un aviso para la comunidad y lista de avisos enviados.
13. Reportes para la asamblea: tarjeta de resumen (ingresos, gastos, saldo, morosos) y
    botones "Descargar PDF" y "Exportar a Excel".
14. Mi perfil: datos personales + foto (obligatoria).
15. Tarifa: monto de la cuota y periodicidad (mensual/bimestral/trimestral), con aviso de
    que el cambio se notifica a los vecinos.
16. Datos del comité: nombre, colonia, cuenta bancaria, contacto de emergencia, vocales.

### C. Vocal (colector)
17. Inicio simple: pagos de hoy, avisos y notificaciones.
18. Registrar pago (mismo flujo simplificado).
19. Avisos (solo lectura/creación).
20. Mi perfil (datos + foto).

### D. Vecino
21. Inicio: notificaciones, avisos del comité, pagos pendientes y su estado actual.
22. Mi historial: resumen de pagos del año y estado de deuda.
23. Mis pagos: lista de recibos; al abrir uno, ver el detalle del recibo con un botón
    grande "ACUSE RECIBIDO" (confirmar que lo recibió).
24. Avisos de la comunidad.
25. Mi perfil (datos + foto).

### E. Super Usuario
26. Panel global: estadísticas, comités activos, alertas.
27. Gestión de comités: crear, suspender, revisar.
28. Auditoría: registro de pagos, cambios y acciones.

## ENTREGABLE
- Un archivo HTML (o varios) con todas las pantallas, cada una en su <section> rotulada.
- Tailwind por CDN; tipografía e iconos de Google (Material Symbols).
- Navegación inferior (NavigationBar) visible en las pantallas internas de cada rol.
- Comenta brevemente arriba de cada sección qué rol y qué pantalla es.
```

---

## Notas para cuando regreses los HTML
- No necesito que el HTML sea funcional; lo uso como **referencia visual** para construir
  los widgets Flutter (colores, espaciados, jerarquía, textos).
- Si tu herramienta limita el tamaño, pídele las pantallas por rol en tandas
  (A+B primero, luego C, D, E).
- El color, la tipografía grande y el tono del lenguaje ya están alineados con el tema
  real de la app ([lib/core/theme/app_theme.dart](lib/core/theme/app_theme.dart)).
