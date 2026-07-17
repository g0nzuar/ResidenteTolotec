import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Maneja un mensaje recibido con la app en SEGUNDO PLANO o cerrada. Debe ser
/// una función top-level con el pragma (FCM la invoca en un isolate aparte).
///
/// No hace falta lógica: cuando el mensaje trae bloque `notification`, Android
/// muestra la notificación en la bandeja automáticamente.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Canal por defecto (debe coincidir con el del AndroidManifest y el que usa la
/// Edge Function send-push: `inquilino_default`).
const _channel = AndroidNotificationChannel(
  'inquilino_default',
  'Notificaciones de Inquilino TOLOTEC',
  description: 'Pagos, avisos, recibos y desperfectos de tu inmueble.',
  importance: Importance.high,
);

final FlutterLocalNotificationsPlugin _localPlugin = FlutterLocalNotificationsPlugin();

/// Configura el canal y muestra las notificaciones cuando la app está ABIERTA
/// (en primer plano FCM no las pinta solo en la barra de Android). Se llama una
/// vez desde `main()` tras inicializar Firebase.
Future<void> setupForegroundNotifications() async {
  await _localPlugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_notification'),
    ),
  );
  await _localPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_channel);

  FirebaseMessaging.onMessage.listen((message) {
    final n = message.notification;
    if (n == null) return;
    // Aviso importante/persistente: notificación fija (no se descarta sola).
    final important = message.data['important'] == 'true';
    _localPlugin.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'inquilino_default',
          'Notificaciones de Inquilino TOLOTEC',
          channelDescription: 'Pagos, avisos, recibos y desperfectos de tu inmueble.',
          icon: 'ic_stat_notification',
          color: const Color(0xFF0F766E),
          importance: Importance.high,
          priority: Priority.high,
          ongoing: important,
          autoCancel: !important,
        ),
      ),
    );
  });
}

/// Notificaciones push (FCM): pide permiso, obtiene el token del dispositivo y
/// lo guarda en `device_tokens` para que el servidor pueda mandarle push a este
/// usuario aunque la app esté cerrada. Ver [docs/PUSH_FCM.md].
class PushService {
  PushService(this._client);

  final SupabaseClient _client;
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  StreamSubscription<String>? _refreshSub;
  String? _registeredUserId;

  /// Pide permiso (Android 13+), obtiene el token y lo asocia a [userId].
  /// Idempotente: volver a llamarla con el mismo usuario no duplica nada.
  Future<void> registerForUser(String userId) async {
    if (_registeredUserId == userId) return;
    _registeredUserId = userId;

    await _fcm.requestPermission();

    try {
      final token = await _fcm.getToken();
      if (token != null) await _saveToken(userId, token);
    } catch (_) {
      // Sin Google Play Services o sin red: se reintenta al próximo arranque.
    }

    await _refreshSub?.cancel();
    _refreshSub = _fcm.onTokenRefresh.listen((t) => _saveToken(userId, t));
  }

  Future<void> _saveToken(String userId, String token) async {
    try {
      await _client.from('device_tokens').upsert({
        'user_id': userId,
        'token': token,
        'platform': 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,token');
    } catch (_) {
      // Offline: la cola de sync no cubre infraestructura; se reintenta luego.
    }
  }

  /// Al cerrar sesión: deja de escuchar y borra el token de este usuario para que
  /// no le sigan llegando push de una cuenta que ya no está en este teléfono.
  Future<void> unregister(String userId) async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    _registeredUserId = null;
    try {
      final token = await _fcm.getToken();
      if (token != null) {
        await _client
            .from('device_tokens')
            .delete()
            .match({'user_id': userId, 'token': token});
      }
      await _fcm.deleteToken();
    } catch (_) {}
  }
}
