import 'dart:typed_data';

import '../../models/app_user.dart';
import '../../models/committee.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/expense.dart';
import '../../models/receipt.dart';
import '../../models/announcement.dart';
import '../../models/app_notification.dart';
import '../../models/anomaly_report.dart';
import '../../models/tariff_change.dart';
import '../../models/legal_document.dart';
import '../../models/staff_profile.dart';
import '../../models/join_request.dart';
import '../../models/meeting.dart';
import '../../models/my_data_export.dart';
import '../../models/enums.dart';
import '../repositories/repositories.dart';
import 'mock_store.dart';

/// Implementaciones de los repositorios respaldadas por [MockStore] (memoria).
///
/// NO usar en producción: los datos se pierden al cerrar la app y no hay
/// validación real de PIN. Es el andamiaje para construir la UI antes de
/// integrar Supabase.

class InMemoryAuthRepository implements AuthRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<AppUser?> currentUser() async => _store.demoAdmin;

  @override
  Future<AppUser> signIn({required String email, required String password}) async {
    // Mock: ignora credenciales y entra como el tesorero de ejemplo.
    return _store.demoAdmin;
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String name,
    UserRole role = UserRole.admin,
  }) async {
    // Mock: entra como el tesorero de ejemplo (datos de demo ya sembrados).
    return _store.demoAdmin;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AppUser> updateProfile({
    required String userId,
    String? name,
    String? email,
    String? photoUrl,
  }) async {
    // Mock: devuelve el usuario de demo con los campos actualizados.
    return _store.demoAdmin.copyWith(name: name, email: email, photoUrl: photoUrl);
  }

  @override
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileExt,
  }) async {
    // Mock: no hay Storage; regresa una URL ficticia (la UI igual la muestra).
    return 'https://example.com/avatars/$userId.$fileExt';
  }

  @override
  Future<void> setActiveCommittee({required String userId, required String committeeId}) async {
    // Mock: el comité activo vive en la sesión en memoria; nada que persistir.
  }

  @override
  Future<InviteAccountResult> inviteMemberAccount({
    required String committeeId,
    required String name,
    required String email,
  }) async {
    // Mock: no hay backend; devuelve una contraseña de ejemplo para la ficha demo.
    return const InviteAccountResult(tempPassword: 'DEMO1234', emailed: false);
  }

  @override
  Future<void> sendPasswordResetCode({required String email}) async {
    // Mock: no envía correo real.
  }

  @override
  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    // Mock: valida solo que el código tenga 6 dígitos, para poder probar la UI.
    if (code.trim().length != 6) {
      throw StateError('Código inválido');
    }
  }

  @override
  Future<List<AppUser>> listAllUsers() async =>
      List<AppUser>.from(_store.users)..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<AppUser> adminUpdateUser({
    required String userId,
    String? name,
    String? email,
    String? phone,
    UserRole? role,
  }) async {
    final i = _store.users.indexWhere((u) => u.id == userId);
    if (i == -1) throw StateError('Cuenta no encontrada');
    final updated = _store.users[i].copyWith(
      name: name,
      email: email,
      phone: phone,
      roleDefault: role,
    );
    _store.users[i] = updated;
    return updated;
  }

  AppUser _patchUser(String userId, AppUser Function(AppUser) f) {
    final i = _store.users.indexWhere((u) => u.id == userId);
    if (i == -1) throw StateError('Cuenta no encontrada');
    final updated = f(_store.users[i]);
    _store.users[i] = updated;
    return updated;
  }

  @override
  Future<String> uploadIne({
    required String userId,
    required String side,
    required Uint8List bytes,
    required String fileExt,
  }) async =>
      '$userId/$side.$fileExt'; // mock: no hay Storage.

  @override
  Future<AppUser> submitIneForReview({
    required String userId,
    required String frontPath,
    required String backPath,
  }) async =>
      _patchUser(userId, (u) => u.copyWith(
            ineFrontPath: frontPath,
            ineBackPath: backPath,
            ineStatus: IdentityStatus.pending,
          ));

  @override
  Future<String> ineSignedUrl(String path) async => 'https://example.com/ine/$path';

  @override
  Future<AppUser> reviewIne({required String userId, required bool approved, String? reason}) async =>
      _patchUser(userId, (u) => u.copyWith(
            ineStatus: approved ? IdentityStatus.approved : IdentityStatus.rejected,
            ineRejectReason: approved ? null : reason,
          ));

  @override
  Future<void> setCommitteeVerified({required String committeeId, required bool verified}) async {
    final i = _store.committees.indexWhere((c) => c.id == committeeId);
    if (i != -1) {
      _store.committees[i] = _store.committees[i].copyWith(
        isVerified: verified,
        verifiedAt: verified ? DateTime.now() : null,
      );
    }
  }

  @override
  Future<List<LegalDocument>> legalDocuments() async => List.unmodifiable(_store.legalDocuments);

  @override
  Future<LegalDocument> updateLegalDocument({
    required String docType,
    required String title,
    required String content,
  }) async {
    final i = _store.legalDocuments.indexWhere((d) => d.docType == docType);
    final updated = (i == -1
            ? LegalDocument(docType: docType, title: title, content: content)
            : _store.legalDocuments[i])
        .copyWith(title: title, content: content, version: (i == -1 ? 1 : _store.legalDocuments[i].version + 1));
    if (i == -1) {
      _store.legalDocuments.add(updated);
    } else {
      _store.legalDocuments[i] = updated;
    }
    return updated;
  }

  @override
  Future<void> acceptAllLegal({required String userId}) async {
    _store.legalAcceptedUserIds.add(userId);
  }

  @override
  Future<bool> hasAcceptedLegal(String userId) async =>
      _store.legalAcceptedUserIds.contains(userId);

  @override
  Future<List<DiscoverableCommittee>> discoverCommittees({String? state, String? search}) async {
    final s = (search ?? '').toLowerCase();
    return _store.committees
        .where((c) =>
            (state == null || state.isEmpty || c.state == state) &&
            (s.isEmpty ||
                c.name.toLowerCase().contains(s) ||
                (c.municipality ?? '').toLowerCase().contains(s) ||
                (c.locality ?? '').toLowerCase().contains(s)))
        .map((c) => DiscoverableCommittee(
              id: c.id,
              name: c.name,
              state: c.state,
              municipality: c.municipality,
              locality: c.locality,
              isVerified: c.isVerified,
              memberStatus: c.id == _store.demoAdmin.activeCommitteeId ? 'member' : 'none',
            ))
        .toList();
  }

  @override
  Future<void> requestToJoin({required String committeeId, String? name}) async {}

  @override
  Future<List<Committee>> myMemberCommittees() async => _store.committees
      .where((c) => c.adminId == _store.demoAdmin.id || c.id == _store.demoAdmin.activeCommitteeId)
      .toList();

  @override
  Future<void> unfollowCommittee(String committeeId) async {}

  @override
  Future<void> cancelJoinRequest(String committeeId) async {}

  @override
  Future<List<JoinRequest>> pendingJoinRequests(String committeeId) async => const [];

  @override
  Future<void> decideJoinRequest({required String requestId, required bool approved, required String byUserId}) async {}

  @override
  Future<Meeting> createMeeting(Meeting meeting) async {
    _store.meetings.add(meeting);
    return meeting;
  }

  @override
  Future<List<Meeting>> meetingsForCommittee(String committeeId) async => _store.meetings
      .where((m) => m.committeeId == committeeId)
      .toList()
    ..sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.scheduledAt.compareTo(a.scheduledAt);
    });

  @override
  Future<void> finishMeeting({required String meetingId, required List<String> attendedMemberIds}) async {
    _store.attendanceByMeeting[meetingId] = attendedMemberIds.toSet();
    final i = _store.meetings.indexWhere((m) => m.id == meetingId);
    if (i != -1) {
      final m = _store.meetings[i];
      _store.meetings[i] = Meeting(
        id: m.id,
        committeeId: m.committeeId,
        reason: m.reason,
        place: m.place,
        scheduledAt: m.scheduledAt,
        createdById: m.createdById,
        status: 'finished',
        createdAt: m.createdAt,
        finishedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<List<String>> meetingAttendance(String meetingId) async =>
      (_store.attendanceByMeeting[meetingId] ?? const <String>{}).toList();

  @override
  Future<List<StaffProfile>> committeeStaff(String committeeId) async {
    final adminId = _store.committees
        .where((c) => c.id == committeeId)
        .map((c) => c.adminId)
        .firstOrNull;
    return _store.users
        .where((u) => u.isStaff && (u.id == adminId || u.activeCommitteeId == committeeId))
        .map((u) => StaffProfile(
              userId: u.id,
              name: u.name,
              photoUrl: u.photoUrl,
              phone: u.phone,
              role: u.roleDefault,
              ineApproved: u.ineApproved,
            ))
        .toList();
  }

  @override
  Future<MyDataExport> exportMyData() async {
    // Mock: devuelve solo el perfil de demo; sin backend no hay historial real.
    return MyDataExport(
      profile: _store.demoAdmin,
      memberships: const [],
      payments: const [],
      receipts: const [],
      consents: const [],
      generatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> deleteMyAccount() async {
    // Mock: no hay backend; simula éxito para poder probar la UI.
  }
}

class InMemoryCommitteeRepository implements CommitteeRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<Committee>> committeesForUser(String userId) async =>
      _store.committees.where((c) => c.adminId == userId).toList();

  @override
  Future<List<Committee>> all() async => List.unmodifiable(_store.committees);

  @override
  Future<Committee?> byId(String committeeId) async =>
      _store.committees.where((c) => c.id == committeeId).firstOrNull;

  @override
  Future<Committee> create(Committee committee) async {
    _store.committees.add(committee);
    return committee;
  }

  @override
  Future<Committee> update(Committee committee) async {
    final i = _store.committees.indexWhere((c) => c.id == committee.id);
    if (i != -1) _store.committees[i] = committee;
    return committee;
  }

  @override
  Future<Committee> changeTariff({
    required Committee committee,
    required double newAmount,
    required BillingFrequency frequency,
    required String byUserId,
    String? reason,
  }) async {
    _store.tariffHistory.add(TariffChange(
      id: 't-${DateTime.now().microsecondsSinceEpoch}',
      committeeId: committee.id,
      oldAmount: committee.tariffAmount,
      newAmount: newAmount,
      changedById: byUserId,
      reason: reason,
      changedAt: DateTime.now(),
    ));
    final updated = committee.copyWith(tariffAmount: newAmount, billingFrequency: frequency);
    final i = _store.committees.indexWhere((c) => c.id == committee.id);
    if (i != -1) _store.committees[i] = updated;
    return updated;
  }

  @override
  Future<List<TariffChange>> tariffHistory(String committeeId) async => _store.tariffHistory
      .where((t) => t.committeeId == committeeId)
      .toList()
    ..sort((a, b) => (b.changedAt ?? DateTime(0)).compareTo(a.changedAt ?? DateTime(0)));
}

class InMemoryMemberRepository implements MemberRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<Member>> byCommittee(String committeeId) async =>
      _store.members.where((m) => m.committeeId == committeeId).toList()
        ..sort((a, b) => a.serviceNumber.compareTo(b.serviceNumber));

  @override
  Future<Member> add(Member member) async {
    _store.members.add(member);
    return member;
  }

  @override
  Future<Member> update(Member member) async {
    final i = _store.members.indexWhere((m) => m.id == member.id);
    if (i != -1) _store.members[i] = member;
    return member;
  }
}

class InMemoryPaymentRepository implements PaymentRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<Payment>> byCommittee(String committeeId, {String? monthCovered}) async =>
      _store.payments
          .where((p) =>
              p.committeeId == committeeId &&
              (monthCovered == null || p.monthCovered == monthCovered))
          .toList();

  @override
  Future<List<Payment>> byMember(String memberId) async =>
      _store.payments.where((p) => p.memberId == memberId).toList();

  @override
  Future<List<Payment>> all() async => _store.payments.toList()
    ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

  @override
  Future<Payment> register(Payment payment) async {
    _store.payments.add(payment);
    return payment;
  }

  @override
  Future<Payment> cancel({
    required String paymentId,
    required String reason,
    required String byUserId,
  }) async {
    final i = _store.payments.indexWhere((p) => p.id == paymentId);
    if (i == -1) throw StateError('Pago no encontrado');
    final cancelled = _store.payments[i].cancel(reason: reason, byUserId: byUserId);
    _store.payments[i] = cancelled;
    return cancelled;
  }
}

class InMemoryReceiptRepository implements ReceiptRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<Receipt>> byMember(String memberId) async =>
      _store.receipts.where((r) => r.memberId == memberId).toList();

  @override
  Future<Receipt?> byPayment(String paymentId) async =>
      _store.receipts.where((r) => r.paymentId == paymentId).firstOrNull;

  @override
  Future<Receipt> create(Receipt receipt) async {
    _store.receipts.add(receipt);
    return receipt;
  }

  @override
  Future<Receipt> acknowledge({required String receiptId, required String byUserId}) async {
    final i = _store.receipts.indexWhere((r) => r.id == receiptId);
    if (i == -1) throw StateError('Recibo no encontrado');
    final acked = _store.receipts[i].acknowledge(byUserId: byUserId);
    _store.receipts[i] = acked;

    // Notifica al tesorero que emitió el recibo (flujo de acuse recibido).
    _store.notifications.add(AppNotification(
      id: 'n-${DateTime.now().microsecondsSinceEpoch}',
      userId: acked.issuedByAdminId,
      type: NotificationType.receiptAcknowledged,
      title: 'Recibo confirmado',
      description: 'Un vecino confirmó la recepción de su recibo.',
      data: {'receipt_id': acked.id},
      createdAt: DateTime.now(),
    ));
    return acked;
  }
}

class InMemoryExpenseRepository implements ExpenseRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<Expense>> byCommittee(String committeeId) async => _store.expenses
      .where((e) => e.committeeId == committeeId)
      .toList()
    ..sort((a, b) => b.expenseDate.compareTo(a.expenseDate));

  @override
  Future<Expense> add(Expense expense) async {
    _store.expenses.add(expense);
    return expense;
  }
}

class InMemoryAnnouncementRepository implements AnnouncementRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<Announcement>> byCommittee(String committeeId) async => _store.announcements
      .where((a) => a.committeeId == committeeId && a.isActive)
      .toList()
    ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

  @override
  Future<Announcement> create(Announcement announcement) async {
    _store.announcements.add(announcement);
    return announcement;
  }

  @override
  Future<void> markRead({
    required String announcementId,
    required String committeeId,
    required String userId,
  }) async {
    _store.announcementReadIds.add(announcementId);
  }

  @override
  Future<Set<String>> readAnnouncementIds(String userId) async =>
      Set<String>.from(_store.announcementReadIds);
}

class InMemoryNotificationRepository implements NotificationRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<List<AppNotification>> forUser(String userId) async => _store.notifications
      .where((n) => n.userId == userId)
      .toList()
    ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

  @override
  Future<AppNotification> create(AppNotification notification) async {
    _store.notifications.add(notification);
    return notification;
  }

  @override
  Future<AppNotification> markRead(String notificationId) async {
    final i = _store.notifications.indexWhere((n) => n.id == notificationId);
    if (i == -1) throw StateError('Notificación no encontrada');
    final read = _store.notifications[i].markRead();
    _store.notifications[i] = read;
    return read;
  }

  @override
  Future<List<NotificationReceipt>> announcementReads({
    required String committeeId,
    required String announcementId,
  }) async =>
      const []; // El fan-out de avisos vive en el backend; en mock no aplica.
}

class InMemoryAnomalyRepository implements AnomalyRepository {
  final MockStore _store = MockStore.instance;

  @override
  Future<AnomalyReport> report(AnomalyReport anomaly) async {
    _store.anomalies.add(anomaly);
    return anomaly;
  }

  @override
  Future<List<AnomalyReport>> byCommittee(String committeeId) async =>
      _store.anomalies.where((a) => a.committeeId == committeeId).toList()
        ..sort((a, b) {
          // Pendientes primero; dentro, más recientes arriba.
          if (a.isAttended != b.isAttended) return a.isAttended ? 1 : -1;
          return (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
        });

  @override
  Future<AnomalyReport> markAttended({required String anomalyId, required String byUserId}) async {
    final i = _store.anomalies.indexWhere((a) => a.id == anomalyId);
    if (i == -1) throw StateError('Anomalía no encontrada');
    final attended = _store.anomalies[i].attend(byUserId: byUserId);
    _store.anomalies[i] = attended;
    return attended;
  }
}
