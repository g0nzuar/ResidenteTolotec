import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../models/committee.dart';
import '../models/enums.dart';
import 'lock_providers.dart';
import 'repository_providers.dart';

/// Usuario en sesión (null = no autenticado). El router escucha este estado
/// para redirigir entre el stack de auth y la app principal por rol.
class SessionNotifier extends Notifier<AppUser?> {
  @override
  AppUser? build() => null;

  /// Carga la sesión existente al arrancar (splash). En modo mock devuelve el
  /// tesorero de ejemplo, por lo que la app abre directo en su dashboard.
  /// Nunca lanza: un error aquí dejaría el splash colgado para siempre.
  Future<void> restore() async {
    try {
      state = await ref.read(authRepositoryProvider).currentUser();
    } catch (_) {
      state = null;
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    state = await ref.read(authRepositoryProvider).signIn(email: email, password: password);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    UserRole role = UserRole.admin,
  }) async {
    state = await ref
        .read(authRepositoryProvider)
        .signUp(email: email, password: password, name: name, role: role);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    // Quita el desbloqueo local: otro usuario en este teléfono no debe heredar el PIN.
    await ref.read(localAuthServiceProvider).clear();
    ref.read(lockProvider.notifier).unlock();
    _realIdentity = null;
    ref.read(previewingProvider.notifier).state = false;
    state = null;
  }

  /// Elimina la cuenta del usuario en sesión (derecho de cancelación ARCO). El
  /// repositorio anonimiza el perfil y cierra la sesión remota; aquí limpiamos el
  /// estado local igual que en [logout]. Lanza `AccountOwnsCommitteeException` si
  /// es tesorero de un comité (no toca la sesión: propaga para que la UI avise).
  Future<void> deleteAccount() async {
    await ref.read(authRepositoryProvider).deleteMyAccount();
    await ref.read(localAuthServiceProvider).clear();
    ref.read(lockProvider.notifier).unlock();
    _realIdentity = null;
    ref.read(previewingProvider.notifier).state = false;
    state = null;
  }

  /// Actualiza datos del perfil del usuario en sesión (nombre, foto, etc.) y los
  /// persiste (en Supabase, tabla `users`).
  Future<void> updateProfile({String? name, String? email, String? photoUrl}) async {
    final u = state;
    if (u == null) return;
    final updated = await ref.read(authRepositoryProvider).updateProfile(
          userId: u.id,
          name: name,
          email: email,
          photoUrl: photoUrl,
        );
    // El comité activo se gestiona aparte; conservar el local si lo había.
    state = updated.copyWith(activeCommitteeId: u.activeCommitteeId ?? updated.activeCommitteeId);
  }

  /// Sube la foto de perfil, la persiste en el perfil y actualiza la sesión.
  Future<void> uploadAvatar({required Uint8List bytes, required String fileExt}) async {
    final u = state;
    if (u == null) return;
    final url = await ref.read(authRepositoryProvider).uploadAvatar(
          userId: u.id,
          bytes: bytes,
          fileExt: fileExt,
        );
    await updateProfile(photoUrl: url);
  }

  /// Recarga el perfil del usuario en sesión (p. ej. tras enviar/aprobar la INE).
  Future<void> refreshUser() async {
    final u = state;
    if (u == null) return;
    final fresh = await ref.read(authRepositoryProvider).currentUser();
    if (fresh != null) {
      state = fresh.copyWith(activeCommitteeId: u.activeCommitteeId ?? fresh.activeCommitteeId);
    }
  }

  /// Sube ambos lados de la INE y la manda a revisión; refresca la sesión para
  /// reflejar el estado `pending`.
  Future<void> submitIne({
    required Uint8List front,
    required String frontExt,
    required Uint8List back,
    required String backExt,
  }) async {
    final u = state;
    if (u == null) return;
    final repo = ref.read(authRepositoryProvider);
    final frontPath = await repo.uploadIne(userId: u.id, side: 'front', bytes: front, fileExt: frontExt);
    final backPath = await repo.uploadIne(userId: u.id, side: 'back', bytes: back, fileExt: backExt);
    final updated = await repo.submitIneForReview(userId: u.id, frontPath: frontPath, backPath: backPath);
    state = updated.copyWith(activeCommitteeId: u.activeCommitteeId ?? updated.activeCommitteeId);
  }

  /// Fija los días de anticipación de los recordatorios de vencimiento (global
  /// del administrador; `users.reminder_days_before`) y actualiza la sesión.
  Future<void> setReminderDays(int days) async {
    final u = state;
    if (u == null) return;
    final updated = await ref.read(authRepositoryProvider).updateReminderDays(userId: u.id, days: days);
    state = updated.copyWith(activeCommitteeId: u.activeCommitteeId ?? updated.activeCommitteeId);
  }

  /// Cambia el comité activo (multi-tenant: el tesorero puede tener varios) y lo
  /// persiste para que sobreviva al reinicio (no volver al onboarding).
  Future<void> setActiveCommittee(String committeeId) async {
    final u = state;
    if (u == null) return;
    state = u.copyWith(activeCommitteeId: committeeId);
    await ref.read(authRepositoryProvider).setActiveCommittee(userId: u.id, committeeId: committeeId);
  }

  AppUser? _realIdentity;

  /// AUDITORÍA (solo super usuario): previsualiza la app como otro rol con la
  /// misma cuenta. Guarda la identidad real para volver con [exitPreview].
  void previewRole(UserRole role) {
    final u = state;
    if (u == null || !u.isSuperUser) return;
    _realIdentity ??= u;
    state = AppUser(
      id: u.id,
      phone: u.phone,
      name: u.name,
      email: u.email,
      photoUrl: u.photoUrl,
      roleDefault: role,
      activeCommitteeId: u.activeCommitteeId,
      isSuperUser: false, // para que el router lo lleve al shell del rol
      ineStatus: IdentityStatus.approved, // no bloquear la vista previa
      createdAt: u.createdAt,
      lastLogin: u.lastLogin,
    );
    ref.read(previewingProvider.notifier).state = true;
  }

  /// Vuelve a la identidad real de super usuario. Conserva el inmueble activo
  /// elegido durante la vista previa (es la MISMA cuenta): si el super creó o
  /// cambió de inmueble mientras auditaba como Administrador, no debe perderse
  /// al volver — de lo contrario el siguiente preview cae de nuevo al onboarding.
  void exitPreview() {
    final real = _realIdentity;
    if (real == null) return;
    final current = state;
    _realIdentity = null;
    state = real.copyWith(
      activeCommitteeId: current?.activeCommitteeId ?? real.activeCommitteeId,
    );
    ref.read(previewingProvider.notifier).state = false;
  }
}

/// `true` cuando el super usuario está previsualizando la app como otro rol.
final previewingProvider = StateProvider<bool>((ref) => false);

final sessionProvider =
    NotifierProvider<SessionNotifier, AppUser?>(SessionNotifier.new);

/// Rol efectivo del usuario en sesión, usado para enrutar y mostrar pantallas.
final currentRoleProvider = Provider<UserRole?>((ref) {
  final user = ref.watch(sessionProvider);
  return user?.roleDefault;
});

/// Comité activo del usuario en sesión (multi-tenant).
final activeCommitteeProvider = FutureProvider<Committee?>((ref) async {
  final user = ref.watch(sessionProvider);
  final committeeId = user?.activeCommitteeId;
  if (committeeId == null) return null;
  return ref.watch(committeeRepositoryProvider).byId(committeeId);
});
