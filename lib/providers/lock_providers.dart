import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/security/local_auth_service.dart';

final localAuthServiceProvider = Provider<LocalAuthService>((ref) => LocalAuthService());

/// Estado del candado del dispositivo: `true` = bloqueado (hay que desbloquear
/// con huella/PIN antes de ver los datos). Solo aplica si hay un PIN configurado.
class LockController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Al arrancar o reanudar: bloquea si el usuario configuró un PIN. Ante
  /// cualquier fallo de almacenamiento seguro, no bloquea (no dejar fuera al usuario).
  Future<void> evaluateOnStart() async {
    try {
      state = await ref.read(localAuthServiceProvider).isPinSet();
    } catch (_) {
      state = false;
    }
  }

  /// Bloquea (al pasar la app a segundo plano), solo si hay PIN configurado.
  Future<void> lockIfConfigured() async {
    try {
      if (await ref.read(localAuthServiceProvider).isPinSet()) state = true;
    } catch (_) {
      /* sin almacenamiento seguro: no bloquear */
    }
  }

  void unlock() => state = false;
}

final lockProvider = NotifierProvider<LockController, bool>(LockController.new);
