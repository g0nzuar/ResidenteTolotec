import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/app_config.dart';
import 'core/push/push_service.dart';
import 'data/local/connectivity_service.dart';
import 'data/local/local_store.dart';
import 'providers/repository_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Supabase + la caché offline solo si está activado
  // (--dart-define=USE_SUPABASE=true). Por defecto la app corre con datos mock
  // (en memoria) y no requiere red ni caché en disco.
  OfflineInfra? offlineInfra;
  if (AppConfig.useSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      // La publishable key (sb_publishable_...) es segura en el cliente; el RLS protege.
      publishableKey: AppConfig.supabaseAnonKey,
    );

    // Firebase + push (FCM). Si falla la inicialización (p. ej. sin Google Play
    // Services) la app sigue funcionando; solo no habrá push.
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await setupForegroundNotifications();
    } catch (_) {}

    await Hive.initFlutter();
    final cacheBox = await Hive.openBox<String>('offline_cache');
    final queueBox = await Hive.openBox<String>('sync_queue');
    offlineInfra = OfflineInfra(
      cache: OfflineCache(HiveKeyValueStore(cacheBox)),
      queue: SyncQueue(HiveKeyValueStore(queueBox)),
      connectivity: RealConnectivityService(),
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        if (offlineInfra != null) offlineInfraProvider.overrideWithValue(offlineInfra),
      ],
      child: const AguaAdminApp(),
    ),
  );
}
