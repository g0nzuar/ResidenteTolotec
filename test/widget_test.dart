// Smoke test del arranque de la app.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:inquilino_tolotec/app.dart';
import 'package:inquilino_tolotec/core/app_info.dart';
import 'package:inquilino_tolotec/features/admin/member_detail_screen.dart';
import 'package:inquilino_tolotec/providers/data_providers.dart';
import 'package:inquilino_tolotec/providers/session_providers.dart';
import 'package:inquilino_tolotec/core/security/local_auth_service.dart';
import 'package:inquilino_tolotec/models/app_user.dart';
import 'package:inquilino_tolotec/data/repositories/repositories.dart';
import 'package:inquilino_tolotec/models/committee.dart';
import 'package:inquilino_tolotec/models/enums.dart';
import 'package:inquilino_tolotec/models/join_request.dart';
import 'package:inquilino_tolotec/models/legal_document.dart';
import 'package:inquilino_tolotec/models/meeting.dart';
import 'package:inquilino_tolotec/models/my_data_export.dart';
import 'package:inquilino_tolotec/models/staff_profile.dart';
import 'package:inquilino_tolotec/providers/lock_providers.dart';
import 'package:inquilino_tolotec/providers/repository_providers.dart';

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
  Future<AppUser> updateReminderDays({required String userId, required int days}) => throw UnimplementedError();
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
  Future<Map<String, int>> staffCountsByCommittee() async => const {};
  @override
  Future<AppUser> adminUpdateUser({required String userId, String? name, String? email, String? phone, UserRole? role}) =>
      throw UnimplementedError();
  @override
  Future<AppUser> setUserSuspended({required String userId, required bool suspended}) => throw UnimplementedError();
  @override
  Future<String> uploadIne({required String userId, required String side, required Uint8List bytes, required String fileExt}) =>
      throw UnimplementedError();
  @override
  Future<AppUser> submitIneForReview({required String userId, required String frontPath, required String backPath}) =>
      throw UnimplementedError();
  @override
  Future<String> ineSignedUrl(String path) => throw UnimplementedError();
  @override
  Future<AppUser> reviewIne({required String userId, required bool approved, String? reason}) =>
      throw UnimplementedError();
  @override
  Future<void> setCommitteeVerified({required String committeeId, required bool verified}) async {}
  @override
  Future<List<LegalDocument>> legalDocuments() async => const [];
  @override
  Future<LegalDocument> updateLegalDocument({required String docType, required String title, required String content}) =>
      throw UnimplementedError();
  @override
  Future<void> acceptAllLegal({required String userId}) async {}
  @override
  Future<bool> hasAcceptedLegal(String userId) async => true;
  @override
  Future<List<StaffProfile>> committeeStaff(String committeeId) async => const [];
  @override
  Future<List<DiscoverableCommittee>> discoverCommittees({String? state, String? search}) async => const [];
  @override
  Future<void> requestToJoin({required String committeeId, String? name}) async {}
  @override
  Future<List<Committee>> myMemberCommittees() async => const [];
  @override
  Future<void> unfollowCommittee(String committeeId) async {}
  @override
  Future<void> cancelJoinRequest(String committeeId) async {}
  @override
  Future<List<JoinRequest>> pendingJoinRequests(String committeeId) async => const [];
  @override
  Future<void> decideJoinRequest({required String requestId, required bool approved, required String byUserId}) async {}
  @override
  Future<Meeting> createMeeting(Meeting meeting) async => meeting;
  @override
  Future<List<Meeting>> meetingsForCommittee(String committeeId) async => const [];
  @override
  Future<void> finishMeeting({required String meetingId, required List<String> attendedMemberIds}) async {}
  @override
  Future<List<String>> meetingAttendance(String meetingId) async => const [];
  @override
  Future<MyDataExport> exportMyData() => throw UnimplementedError();
  @override
  Future<void> deleteMyAccount() async {}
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
          useSupabaseProvider.overrideWithValue(false),
          authRepositoryProvider.overrideWithValue(_NoSessionAuthRepository()),
          localAuthServiceProvider.overrideWithValue(_FakeLocalAuth()),
        ],
        child: const AguaAdminApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppInfo.tagline), findsOneWidget);
    expect(find.text('Crear cuenta'), findsOneWidget);
  });

  testWidgets('la ficha del residente muestra "Su contrato" y "Su habitación"', (tester) async {
    final container = ProviderContainer(
      overrides: [useSupabaseProvider.overrideWithValue(false)],
    );
    addTearDown(container.dispose);
    // Sesión demo (tesorero de ejemplo) con el inmueble c-1 activo.
    await container.read(sessionProvider.notifier).restore();
    await container.read(sessionProvider.notifier).setActiveCommittee('c-1');
    final members = await container.read(membersProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: MemberDetailScreen(memberId: members.first.id)),
      ),
    );
    await tester.pumpAndSettle();

    // Las tarjetas gemelas de acceso deben estar SIEMPRE en la ficha.
    expect(find.text('Su contrato'), findsOneWidget);
    expect(find.text('Su habitación'), findsOneWidget);
  });
}
