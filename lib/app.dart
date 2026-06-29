import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/app_user.dart';
import 'core/app_info.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/data_providers.dart';
import 'providers/lock_providers.dart';
import 'providers/push_providers.dart';
import 'providers/session_providers.dart';

/// Raíz de la app: tema (claro/oscuro) + router por rol. Observa el ciclo de
/// vida para volver a bloquear (huella/PIN) al pasar a segundo plano.
class AguaAdminApp extends ConsumerStatefulWidget {
  const AguaAdminApp({super.key});

  @override
  ConsumerState<AguaAdminApp> createState() => _AguaAdminAppState();
}

class _AguaAdminAppState extends ConsumerState<AguaAdminApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Si ya hay sesión al arrancar (restaurada), registra el token de push.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(sessionProvider);
      if (user != null) ref.read(pushServiceProvider)?.registerForUser(user.id);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al salir/ocultar la app, re-bloquea si hay desbloqueo configurado.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      ref.read(lockProvider.notifier).lockIfConfigured();
    }
    // Al volver del segundo plano, refresca avisos/campana/anomalías por si
    // llegó algo mientras la app no escuchaba (respaldo de Realtime y del modo
    // sin conexión). Esto resuelve el "tengo que salir y entrar para verlo".
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(myNotificationsProvider);
      ref.invalidate(committeeAnomaliesProvider);
      ref.invalidate(announcementsProvider);
      ref.invalidate(membersProvider);
      ref.invalidate(committeePaymentsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Registra/baja el token de push según entre o salga la sesión.
    ref.listen<AppUser?>(sessionProvider, (prev, next) {
      final push = ref.read(pushServiceProvider);
      if (push == null) return;
      if (next != null && prev?.id != next.id) {
        push.registerForUser(next.id);
      } else if (next == null && prev != null) {
        push.unregister(prev.id);
      }
    });

    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
