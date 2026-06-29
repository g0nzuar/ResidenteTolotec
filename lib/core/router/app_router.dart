import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/app_user.dart';
import '../../models/enums.dart';
import '../../providers/session_providers.dart';
import '../../providers/lock_providers.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/lock_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/legal_view.dart';
import '../../features/admin/admin_shell.dart';
import '../../features/vocal/vocal_shell.dart';
import '../../features/member/member_shell.dart';
import '../../features/super_user/super_user_shell.dart';
import '../../features/common/splash_screen.dart';

/// Rutas raíz, una por rol. Cada shell maneja su propia navegación interna
/// (NavigationBar) para mantener el routing simple en esta etapa.
abstract class Routes {
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/entrar';
  static const register = '/crear-cuenta';
  static const forgotPassword = '/recuperar';
  static const lock = '/bloqueo';
  static const admin = '/admin';
  static const vocal = '/vocal';
  static const member = '/member';
  static const superUser = '/super';
}

/// Decide la ruta inicial según el usuario en sesión y su rol.
String _homeFor(AppUser? user) {
  if (user == null) return Routes.onboarding;
  if (user.isSuperUser) return Routes.superUser;
  return switch (user.roleDefault) {
    UserRole.admin => Routes.admin,
    UserRole.vocal => Routes.vocal,
    UserRole.member => Routes.member,
  };
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final user = ref.read(sessionProvider);
      final locked = ref.read(lockProvider);
      final loc = state.matchedLocation;

      // El splash deja que el usuario se restaure antes de decidir.
      if (loc == Routes.splash) return null;

      final loggedIn = user != null;
      const authRoutes = {Routes.onboarding, Routes.login, Routes.register, Routes.forgotPassword};
      if (!loggedIn) return authRoutes.contains(loc) ? null : Routes.onboarding;

      // Autenticado pero con candado activo: exigir desbloqueo primero.
      if (locked) return loc == Routes.lock ? null : Routes.lock;
      if (loc == Routes.lock) return _homeFor(user);

      // Autenticado y desbloqueado: forzar la ruta que corresponde a su rol.
      final home = _homeFor(user);
      return loc == home ? null : home;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.onboarding, builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: Routes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: Routes.lock, builder: (_, _) => const LockScreen()),
      GoRoute(path: Routes.admin, builder: (_, _) => const LegalGate(child: AdminShell())),
      GoRoute(path: Routes.vocal, builder: (_, _) => const LegalGate(child: VocalShell())),
      GoRoute(path: Routes.member, builder: (_, _) => const LegalGate(child: MemberShell())),
      GoRoute(path: Routes.superUser, builder: (_, _) => const LegalGate(child: SuperUserShell())),
    ],
  );
});

/// Puente entre el estado de sesión (Riverpod) y go_router para que el router
/// se reevalúe al iniciar/cerrar sesión.
class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(Ref ref) {
    ref.listen(sessionProvider, (_, _) => notifyListeners());
    ref.listen(lockProvider, (_, _) => notifyListeners());
  }
}
