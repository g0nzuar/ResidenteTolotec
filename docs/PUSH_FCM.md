# Notificaciones push de Android (FCM) — estado

Objetivo: que al insertarse una fila en `notifications` (acuse de recibo, nuevo
aviso, anomalía reportada, cambio de tarifa) le llegue al usuario una
**notificación emergente** aunque la app esté cerrada.

## HECHO (2026-06-28)

### App (Flutter)
- `firebase_core` + `firebase_messaging` en `pubspec.yaml`.
- `applicationId = el.agua.android` (coincide con el paquete de Firebase) y
  `google-services.json` en `android/app/`; plugin `com.google.gms.google-services`
  en `android/settings.gradle.kts` + `android/app/build.gradle.kts`.
- Permiso `POST_NOTIFICATIONS` + canal por defecto `el_agua_default` en el Manifest.
- `Firebase.initializeApp()` + handler de segundo plano en [lib/main.dart](../lib/main.dart)
  (solo cuando `USE_SUPABASE=true`).
- [lib/core/push/push_service.dart](../lib/core/push/push_service.dart): pide
  permiso, obtiene el token FCM y lo guarda en `device_tokens` (upsert por
  `user_id,token`); escucha `onTokenRefresh`; borra el token al cerrar sesión.
- Enganche al ciclo de sesión en [lib/app.dart](../lib/app.dart): registra el
  token al entrar (o al arrancar con sesión) y lo da de baja al salir.

### Servidor (Supabase)
- Tabla `device_tokens` (migr. 020), RLS por usuario.
- **Edge Function `send-push`** (verify_jwt=false; auth por header `x-push-secret`):
  busca los tokens del `user_id`, obtiene un access token OAuth2 firmando un JWT
  con el service account (Web Crypto, RS256) y envía vía **FCM HTTP v1**. Limpia
  tokens muertos (404/UNREGISTERED). Si falta `FCM_SERVICE_ACCOUNT`, no-op seguro.
- **Disparo automático**: `pg_net` (migr. 023) + trigger `trg_notify_push`
  (migr. 024) en `INSERT` de `notifications` → `public.notify_push()` (SECURITY
  DEFINER) llama a `send-push` con el secreto del Vault (`push_hook_secret`).

## Secretos de la Edge Function — ✅ HECHO (verificado 2026-07-09)

Ambos secretos ya están configurados en el proyecto `rlrgrorwhekbyvhcbrbw`: los
logs de `send-push` muestran 200 con tiempos de ~400-600 ms (trabajo FCM real;
un no-op por falta de `FCM_SERVICE_ACCOUNT` tardaría milisegundos y un
`PUSH_HOOK_SECRET` incorrecto devolvería 401). Referencia por si hay que
reponerlos (p. ej. al rotar la clave del service account):

1. **`FCM_SERVICE_ACCOUNT`** = contenido completo del JSON del service account
   de Firebase `inquilino-tolotec` (Configuración → Cuentas de servicio →
   *Generar nueva clave privada*).
2. **`PUSH_HOOK_SECRET`** = el valor del secreto `push_hook_secret` guardado en
   Vault (Dashboard → Database → Vault; el trigger ya lo usa; debe ser idéntico).

Ponerlos en: **Dashboard → Project Settings → Edge Functions → Secrets**
(o `Functions → send-push → Secrets`). Alternativa por CLI:
`supabase secrets set --project-ref rlrgrorwhekbyvhcbrbw FCM_SERVICE_ACCOUNT=... PUSH_HOOK_SECRET=...`
(requiere `supabase login` o `SUPABASE_ACCESS_TOKEN`). ⚠️ JAMÁS usar el ref de
El Agua (`nwgehorqgqshcgrjlogo`).

## Verificación (en dispositivo real, FCM no corre en emulador sin Google Play)
1. Instalar el APK, iniciar sesión → debe aparecer una fila en `device_tokens`.
2. Con la app CERRADA, generar una notificación (p. ej. desde otra cuenta dar
   acuse de recibo, o publicar un aviso) → debe llegar el push a la bandeja.
3. Si no llega: revisar logs de la función `send-push` y la cola de `pg_net`
   (`select * from net._http_response order by created desc limit 5;`).

## Nota de seguridad
- El JSON del service account es secreto: va SOLO en el secret de la función,
  nunca en la app ni en el repo (ya está en `.gitignore`).
