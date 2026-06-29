// Smoke test del arranque de la app.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aguaadmin/app.dart';
import 'package:aguaadmin/core/security/local_auth_service.dart';
import 'package:aguaadmin/models/app_user.dart';
import 'package:aguaadmin/data/repositories/repositories.dart';
import 'package:aguaadmin/models/enums.dart';
import 'package:aguaadmin/providers/lock_providers.dart';
import 'package:aguaadmin/providers/repository_providers.dart';

/// Auth sin sesión activa: fuerza que la app aterrice en el onboarding.
class _NoSessionAuthRepository implements AuthRepository {
  @override
  Future<AppUser?> currentUser() async => null;
  @override
  Future<AppUser> signIn({required String email, required String password}) =>
      throw UnimplementedError();
  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String name,
    UserRole role = UserRole.admin,
  }) =>
      throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  Future<AppUser> updateProfile({required String userId, String? name, String? email, String? photoUrl}) =>
      throw UnimplementedError();
  @override
  Future<String> uploadAvatar({required String userId, required Uint8List bytes, required String fileExt}) =>
      throw UnimplementedError();
  @override
  Future<void> setActiveCommittee({required String userId, required String committeeId}) async {}
  @override
  Future<InviteAccountResult> inviteMemberAccount({required String committeeId, required String name, required String email}) =>
      throw UnimplementedError();
  @override
  Future<void> sendPasswordResetCode({required String email}) async {}
  @override
  Future<void> resetPasswordWithCode({required String email, required String code, required String newPassword}) async {}
  @override
  Future<List<AppUser>> listAllUsers() async => const [];
  @override
  Future<AppUser> adminUpdateUser({required String userId, String? name, String? email, String? phone, UserRole? role}) =>
      throw UnimplementedError();
}

/// LocalAuthService falso: sin plugin nativo (no hay PIN) para que el splash no
/// dependa del almacenamiento seguro en pruebas.
class _FakeLocalAuth extends LocalAuthService {
  @override
  Future<bool> isPinSet() async => false;
}

void main() {
  testWidgets('sin sesión, muestra el onboarding', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_NoSessionAuthRepository()),
          localAuthServiceProvider.overrideWithValue(_FakeLocalAuth()),
        ],
        child: const AguaAdminApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gestión sencilla para comités de agua'), findsOneWidget);
    expect(find.text('Crear cuenta'), findsOneWidget);
  });
}
