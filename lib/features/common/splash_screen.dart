import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_info.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/lock_providers.dart';
import '../../providers/session_providers.dart';

/// Pantalla de arranque: restaura la sesión guardada y redirige.
/// En modo mock encuentra al tesorero de ejemplo y entra directo al dashboard.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ref.read(sessionProvider.notifier).restore();
      // Si hay un PIN configurado, arrancar bloqueado (el router enviará a /bloqueo).
      await ref.read(lockProvider.notifier).evaluateOnStart();
      if (!mounted) return;
      final user = ref.read(sessionProvider);
      context.go(user == null ? Routes.onboarding : _initialFor(ref));
    });
  }

  String _initialFor(WidgetRef ref) {
    final user = ref.read(sessionProvider)!;
    if (user.isSuperUser) return Routes.superUser;
    return switch (user.roleDefault.name) {
      'admin' => Routes.admin,
      'vocal' => Routes.vocal,
      _ => Routes.member,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Image.asset(AppInfo.logoAsset, width: 88, height: 88),
            ),
            const SizedBox(height: 16),
            Text(AppInfo.name,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}
