import 'dart:async';

import '../../core/ids.dart';
import '../../models/announcement.dart';
import '../../models/anomaly_report.dart';
import '../../models/app_notification.dart';
import '../../models/catalog_entry.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../models/expense.dart';
import '../../models/finance_summary.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/receipt.dart';
import '../../models/tariff_change.dart';
import '../local/connectivity_service.dart';
import '../local/local_store.dart';
import '../repositories/repositories.dart';

/// Decoradores offline-first sobre los repos reales (Supabase).
///
/// LECTURA: red primero (con timeout); si hay error de red o estamos sin señal,
/// se sirve la última copia cacheada. Así las pantallas de consulta funcionan
/// sin conexión.
///
/// ESCRITURA: si hay red, va directo y se refresca la caché; si no, la operación
/// se aplica de forma optimista en la caché y se encola para sincronizar al
/// recuperar señal (ver [SyncRunner]). Solo se encola ante errores de red; un
/// error de servidor (RLS/validación) se propaga a la UI.
const _timeout = Duration(seconds: 10);

abstract class _OfflineBase {
  _OfflineBase(this.infra, this.sync);
  final OfflineInfra infra;
  final SyncRunner sync;

  Future<List<T>> readList<T>(
    String key,
    Future<List<T>> Function() fetch,
    Map<String, dynamic> Function(T) toJson,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    if (infra.connectivity.isOnline) {
      try {
        final fresh = await fetch().timeout(_timeout);
        await infra.cache.writeList(key, fresh.map(toJson).toList());
        unawaited(sync.flush());
        return fresh;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    return infra.cache.readList(key).map(fromJson).toList();
  }

  Future<T?> readOne<T>(
    String key,
    Future<T?> Function() fetch,
    Map<String, dynamic> Function(T) toJson,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    if (infra.connectivity.isOnline) {
      try {
        final fresh = await fetch().timeout(_timeout);
        if (fresh == null) {
          await infra.cache.writeList(key, const []); // marca "consultado, vacío"
        } else {
          await infra.cache.writeOne(key, toJson(fresh));
        }
        unawaited(sync.flush());
        return fresh;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    final cached = infra.cache.readOne(key);
    return cached == null ? null : fromJson(cached);
  }

  /// Crea/actualiza una entidad: online directo (+ refresca caché) u offline
  /// (optimista en caché + encola). [cacheKeys] son las listas a actualizar.
  Future<T> mutate<T>({
    required String opType,
    required Map<String, dynamic> payload,
    required Future<T> Function() onlineCall,
    required Map<String, dynamic> Function(T) toJson,
    required T optimistic,
    required List<String> cacheKeys,
    required String idField,
  }) async {
    if (infra.connectivity.isOnline) {
      try {
        final saved = await onlineCall().timeout(_timeout);
        final row = toJson(saved);
        for (final k in cacheKeys) {
          await infra.cache.upsertInList(k, row, idField);
        }
        unawaited(sync.flush());
        return saved;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    await infra.queue.add(SyncOp(id: newId(), type: opType, payload: payload, createdAt: DateTime.now()));
    for (final k in cacheKeys) {
      await infra.cache.upsertInList(k, payload, idField);
    }
    return optimistic;
  }
}

// ---- Claves de caché (compartidas entre lectura y escritura optimista) ----
String _kMembers(String committeeId) => 'members:byCommittee:$committeeId';
String _kBillingHistory(String memberId) => 'billing_history:byMember:$memberId';
String _kPaymentsByCommittee(String committeeId, String? month) =>
    'payments:byCommittee:$committeeId:${month ?? 'all'}';
String _kPaymentsByMember(String memberId) => 'payments:byMember:$memberId';
const _kPaymentsAll = 'payments:all';
String _kReceiptsByMember(String memberId) => 'receipts:byMember:$memberId';
String _kReceiptByPayment(String paymentId) => 'receipt:byPayment:$paymentId';
String _kCommitteesByUser(String userId) => 'committees:byUser:$userId';
const _kCommitteesAll = 'committees:all';
String _kCommittee(String committeeId) => 'committee:$committeeId';
String _kTariff(String committeeId) => 'tariff:$committeeId';
String _kExpenses(String committeeId) => 'expenses:byCommittee:$committeeId';
String _kAnnouncements(String committeeId) => 'announcements:byCommittee:$committeeId';
String _kAnnouncementReads(String userId) => 'announcement_reads:byUser:$userId';
String _kNotifications(String userId) => 'notifications:byUser:$userId';
String _kAnomalies(String committeeId) => 'anomalies:byCommittee:$committeeId';
const _kPaymentMethods = 'catalog:payment_methods';
const _kExpenseCategories = 'catalog:expense_categories';

class OfflineCommitteeRepository extends _OfflineBase implements CommitteeRepository {
  OfflineCommitteeRepository(this._online, super.infra, super.sync);
  final CommitteeRepository _online;

  @override
  Future<List<Committee>> committeesForUser(String userId) => readList(
      _kCommitteesByUser(userId), () => _online.committeesForUser(userId), (c) => c.toJson(), Committee.fromJson);

  @override
  Future<List<Committee>> all() =>
      readList(_kCommitteesAll, () => _online.all(), (c) => c.toJson(), Committee.fromJson);

  @override
  Future<Committee?> byId(String committeeId) => readOne(
      _kCommittee(committeeId), () => _online.byId(committeeId), (c) => c.toJson(), Committee.fromJson);

  @override
  Future<List<TariffChange>> tariffHistory(String committeeId) => readList(
      _kTariff(committeeId), () => _online.tariffHistory(committeeId), (t) => t.toJson(), TariffChange.fromJson);

  // La configuración del comité se hace con conexión: si está offline, el error
  // de red se propaga (no se encola) y la UI lo muestra.
  @override
  Future<Committee> create(Committee committee) => _online.create(committee);
  @override
  Future<Committee> update(Committee committee) => _online.update(committee);
  @override
  Future<Committee> changeTariff({
    required Committee committee,
    required double newAmount,
    required BillingFrequency frequency,
    required String byUserId,
    String? reason,
  }) =>
      _online.changeTariff(
          committee: committee, newAmount: newAmount, frequency: frequency, byUserId: byUserId, reason: reason);

  // Archivar/eliminar inmueble requiere conexión (afecta el padrón/historial).
  @override
  Future<void> archive(String committeeId) => _online.archive(committeeId);
  @override
  Future<void> delete(String committeeId) => _online.delete(committeeId);

  // Sin caché: es un agregado secundario (tarjeta de transparencia), no crítico
  // para operar sin conexión; requiere red igual que archive/delete.
  @override
  Future<FinanceSummary> financeSummary(String committeeId) => _online.financeSummary(committeeId);
}

class OfflineCatalogRepository extends _OfflineBase implements CatalogRepository {
  OfflineCatalogRepository(this._online, super.infra, super.sync);
  final CatalogRepository _online;

  // Alimentan el flujo offline-first de registrar pagos/gastos (a diferencia
  // de `rooms`, que no requiere caché): se leen con el mismo patrón red-primero
  // + fallback a caché que el resto de listas.
  @override
  Future<List<CatalogEntry>> paymentMethods() => readList(
      _kPaymentMethods, () => _online.paymentMethods(), (e) => e.toJson(), CatalogEntry.fromJson);

  @override
  Future<List<CatalogEntry>> expenseCategories() => readList(
      _kExpenseCategories, () => _online.expenseCategories(), (e) => e.toJson(), CatalogEntry.fromJson);

  // Solo el Superadmin escribe catálogos, y siempre con conexión: directo, sin
  // encolar (mismo criterio que `CommitteeRepository.create`/`update`).
  @override
  Future<CatalogEntry> upsertPaymentMethod(CatalogEntry entry) => _online.upsertPaymentMethod(entry);

  @override
  Future<CatalogEntry> upsertExpenseCategory(CatalogEntry entry) => _online.upsertExpenseCategory(entry);
}

class OfflineMemberRepository extends _OfflineBase implements MemberRepository {
  OfflineMemberRepository(this._online, super.infra, super.sync);
  final MemberRepository _online;

  @override
  Future<List<Member>> byCommittee(String committeeId) => readList(
      _kMembers(committeeId), () => _online.byCommittee(committeeId), (m) => m.toJson(), Member.fromJson);

  // Aggregado del super usuario: online directo (las pantallas del super van con red).
  @override
  Future<Map<String, int>> memberCountsByCommittee() => _online.memberCountsByCommittee();

  @override
  Future<Member> add(Member member) => mutate(
        opType: 'committee_members.add',
        payload: member.toJson(),
        onlineCall: () => _online.add(member),
        toJson: (m) => m.toJson(),
        optimistic: member,
        cacheKeys: [_kMembers(member.committeeId)],
        idField: 'member_id',
      );

  @override
  Future<Member> update(Member member) => mutate(
        opType: 'committee_members.update',
        payload: member.toJson(),
        onlineCall: () => _online.update(member),
        toJson: (m) => m.toJson(),
        optimistic: member,
        cacheKeys: [_kMembers(member.committeeId)],
        idField: 'member_id',
      );

  // Cambiar la cuota toca tariff_history + committee_members: requiere conexión
  // (si está offline, el error de red se propaga y la UI lo muestra).
  @override
  Future<Member> changeBilling({
    required Member member,
    required double newAmount,
    required BillingFrequency frequency,
    required DateTime nextDueDate,
    DateTime? endDate,
    required String byUserId,
    String? reason,
  }) =>
      _online.changeBilling(
        member: member,
        newAmount: newAmount,
        frequency: frequency,
        nextDueDate: nextDueDate,
        endDate: endDate,
        byUserId: byUserId,
        reason: reason,
      );

  @override
  Future<List<TariffChange>> billingHistory(String memberId) => readList(
      _kBillingHistory(memberId), () => _online.billingHistory(memberId), (t) => t.toJson(), TariffChange.fromJson);

  // Asignar habitación es una acción de gestión con conexión (update dirigido de
  // room_id que permite null); el error de red se propaga a la UI.
  @override
  Future<Member> assignRoom({required Member member, String? roomId}) =>
      _online.assignRoom(member: member, roomId: roomId);
}

class OfflinePaymentRepository extends _OfflineBase implements PaymentRepository {
  OfflinePaymentRepository(this._online, super.infra, super.sync);
  final PaymentRepository _online;

  @override
  Future<List<Payment>> byCommittee(String committeeId, {String? monthCovered}) => readList(
        _kPaymentsByCommittee(committeeId, monthCovered),
        () => _online.byCommittee(committeeId, monthCovered: monthCovered),
        (p) => p.toJson(),
        Payment.fromJson,
      );

  @override
  Future<List<Payment>> byMember(String memberId) => readList(
      _kPaymentsByMember(memberId), () => _online.byMember(memberId), (p) => p.toJson(), Payment.fromJson);

  @override
  Future<List<Payment>> all() =>
      readList(_kPaymentsAll, () => _online.all(), (p) => p.toJson(), Payment.fromJson);

  @override
  Future<Payment> register(Payment payment) => mutate(
        opType: 'payments.register',
        payload: payment.toJson(),
        onlineCall: () => _online.register(payment),
        toJson: (p) => p.toJson(),
        optimistic: payment,
        cacheKeys: [
          _kPaymentsByMember(payment.memberId),
          _kPaymentsByCommittee(payment.committeeId, null),
          _kPaymentsByCommittee(payment.committeeId, payment.monthCovered),
          _kPaymentsAll,
        ],
        idField: 'payment_id',
      );

  @override
  Future<Payment> cancel({required String paymentId, required String reason, required String byUserId}) async {
    if (infra.connectivity.isOnline) {
      try {
        final saved = await _online.cancel(paymentId: paymentId, reason: reason, byUserId: byUserId).timeout(_timeout);
        await _patchCachedPayment(saved);
        unawaited(sync.flush());
        return saved;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    // Offline: marca el pago cacheado como anulado y encola la operación.
    final cached = _findCachedPayment(paymentId);
    final cancelled = cached?.cancel(reason: reason, byUserId: byUserId);
    await infra.queue.add(SyncOp(
      id: newId(),
      type: 'payments.cancel',
      payload: {'payment_id': paymentId, 'reason': reason, 'by_user_id': byUserId},
      createdAt: DateTime.now(),
    ));
    if (cancelled != null) await _patchCachedPayment(cancelled);
    return cancelled ??
        Payment(
          id: paymentId,
          committeeId: '',
          memberId: '',
          amount: 0,
          paymentDate: DateTime.now(),
          monthCovered: '',
          registeredById: byUserId,
          isCancelled: true,
          cancellationReason: reason,
          cancelledById: byUserId,
        );
  }

  Payment? _findCachedPayment(String paymentId) {
    for (final key in infra.cache.keys.where((k) => k.startsWith('payments:'))) {
      final row = infra.cache.readList(key).where((e) => e['payment_id'] == paymentId).firstOrNull;
      if (row != null) return Payment.fromJson(row);
    }
    return null;
  }

  Future<void> _patchCachedPayment(Payment p) async {
    for (final key in infra.cache.keys.where((k) => k.startsWith('payments:'))) {
      // Solo actualiza en las listas donde ya existía el pago.
      if (infra.cache.readList(key).any((e) => e['payment_id'] == p.id)) {
        await infra.cache.upsertInList(key, p.toJson(), 'payment_id');
      }
    }
  }
}

class OfflineReceiptRepository extends _OfflineBase implements ReceiptRepository {
  OfflineReceiptRepository(this._online, super.infra, super.sync);
  final ReceiptRepository _online;

  @override
  Future<List<Receipt>> byMember(String memberId) => readList(
      _kReceiptsByMember(memberId), () => _online.byMember(memberId), (r) => r.toJson(), Receipt.fromJson);

  @override
  Future<Receipt?> byPayment(String paymentId) => readOne(
      _kReceiptByPayment(paymentId), () => _online.byPayment(paymentId), (r) => r.toJson(), Receipt.fromJson);

  @override
  Future<Receipt> create(Receipt receipt) => mutate(
        opType: 'receipts.create',
        payload: receipt.toJson(),
        onlineCall: () => _online.create(receipt),
        toJson: (r) => r.toJson(),
        optimistic: receipt,
        cacheKeys: [_kReceiptsByMember(receipt.memberId)],
        idField: 'receipt_id',
      );

  @override
  Future<Receipt> acknowledge({required String receiptId, required String byUserId}) async {
    if (infra.connectivity.isOnline) {
      try {
        final saved = await _online.acknowledge(receiptId: receiptId, byUserId: byUserId).timeout(_timeout);
        await _patchCachedReceipt(saved);
        unawaited(sync.flush());
        return saved;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    final cached = _findCachedReceipt(receiptId);
    final acked = cached?.acknowledge(byUserId: byUserId);
    await infra.queue.add(SyncOp(
      id: newId(),
      type: 'receipts.acknowledge',
      payload: {'receipt_id': receiptId, 'by_user_id': byUserId},
      createdAt: DateTime.now(),
    ));
    if (acked != null) await _patchCachedReceipt(acked);
    return acked ??
        Receipt(id: receiptId, paymentId: '', committeeId: '', memberId: '', issuedByAdminId: '',
            acknowledgedAt: DateTime.now(), acknowledgedById: byUserId);
  }

  Receipt? _findCachedReceipt(String receiptId) {
    for (final key in infra.cache.keys.where((k) => k.startsWith('receipt'))) {
      final row = infra.cache.readList(key).where((e) => e['receipt_id'] == receiptId).firstOrNull;
      if (row != null) return Receipt.fromJson(row);
    }
    return null;
  }

  Future<void> _patchCachedReceipt(Receipt r) async {
    for (final key in infra.cache.keys.where((k) => k.startsWith('receipt'))) {
      if (infra.cache.readList(key).any((e) => e['receipt_id'] == r.id)) {
        await infra.cache.upsertInList(key, r.toJson(), 'receipt_id');
      }
    }
  }
}

class OfflineExpenseRepository extends _OfflineBase implements ExpenseRepository {
  OfflineExpenseRepository(this._online, super.infra, super.sync);
  final ExpenseRepository _online;

  @override
  Future<List<Expense>> byCommittee(String committeeId) => readList(
      _kExpenses(committeeId), () => _online.byCommittee(committeeId), (e) => e.toJson(), Expense.fromJson);

  @override
  Future<Expense> add(Expense expense) => mutate(
        opType: 'expenses.add',
        payload: expense.toJson(),
        onlineCall: () => _online.add(expense),
        toJson: (e) => e.toJson(),
        optimistic: expense,
        cacheKeys: [_kExpenses(expense.committeeId)],
        idField: 'expense_id',
      );
}

class OfflineAnnouncementRepository extends _OfflineBase implements AnnouncementRepository {
  OfflineAnnouncementRepository(this._online, super.infra, super.sync);
  final AnnouncementRepository _online;

  @override
  Future<List<Announcement>> byCommittee(String committeeId) => readList(
      _kAnnouncements(committeeId), () => _online.byCommittee(committeeId), (a) => a.toJson(), Announcement.fromJson);

  @override
  Future<Announcement> create(Announcement announcement) => mutate(
        opType: 'announcements.create',
        payload: announcement.toJson(),
        onlineCall: () => _online.create(announcement),
        toJson: (a) => a.toJson(),
        optimistic: announcement,
        cacheKeys: [_kAnnouncements(announcement.committeeId)],
        idField: 'announcement_id',
      );

  @override
  Future<void> markRead({
    required String announcementId,
    required String committeeId,
    required String userId,
  }) async {
    final key = _kAnnouncementReads(userId);
    // Optimista en caché para que el "Visto" se vea de inmediato.
    await infra.cache.upsertInList(key, {'announcement_id': announcementId}, 'announcement_id');
    if (infra.connectivity.isOnline) {
      try {
        await _online
            .markRead(announcementId: announcementId, committeeId: committeeId, userId: userId)
            .timeout(_timeout);
        unawaited(sync.flush());
        return;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    await infra.queue.add(SyncOp(
      id: newId(),
      type: 'announcement_reads.markRead',
      payload: {'announcement_id': announcementId, 'committee_id': committeeId, 'user_id': userId},
      createdAt: DateTime.now(),
    ));
  }

  @override
  Future<Set<String>> readAnnouncementIds(String userId) async {
    final key = _kAnnouncementReads(userId);
    if (infra.connectivity.isOnline) {
      try {
        final ids = await _online.readAnnouncementIds(userId).timeout(_timeout);
        await infra.cache.writeList(key, ids.map((id) => {'announcement_id': id}).toList());
        return ids;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    return infra.cache.readList(key).map((e) => e['announcement_id'] as String).toSet();
  }
}

class OfflineNotificationRepository extends _OfflineBase implements NotificationRepository {
  OfflineNotificationRepository(this._online, super.infra, super.sync);
  final NotificationRepository _online;

  @override
  Future<List<AppNotification>> forUser(String userId) => readList(
      _kNotifications(userId), () => _online.forUser(userId), (n) => n.toJson(), AppNotification.fromJson);

  @override
  Future<AppNotification> create(AppNotification notification) => mutate(
        opType: 'notifications.create',
        payload: notification.toJson(),
        onlineCall: () => _online.create(notification),
        toJson: (n) => n.toJson(),
        optimistic: notification,
        cacheKeys: [_kNotifications(notification.userId)],
        idField: 'notification_id',
      );

  @override
  Future<AppNotification> markRead(String notificationId) async {
    if (infra.connectivity.isOnline) {
      try {
        final saved = await _online.markRead(notificationId).timeout(_timeout);
        await _patchCachedNotif(saved);
        unawaited(sync.flush());
        return saved;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    final cached = _findCachedNotif(notificationId);
    final read = cached?.markRead();
    await infra.queue.add(SyncOp(
      id: newId(),
      type: 'notifications.markRead',
      payload: {'notification_id': notificationId},
      createdAt: DateTime.now(),
    ));
    if (read != null) await _patchCachedNotif(read);
    return read ??
        AppNotification(
            id: notificationId, userId: '', type: NotificationType.newAnnouncement, title: '', isRead: true);
  }

  @override
  Future<List<NotificationReceipt>> announcementReads({
    required String committeeId,
    required String announcementId,
  }) =>
      // Vista del tesorero/vocal: requiere conexión (no se cachea).
      _online.announcementReads(committeeId: committeeId, announcementId: announcementId);

  AppNotification? _findCachedNotif(String id) {
    for (final key in infra.cache.keys.where((k) => k.startsWith('notifications:'))) {
      final row = infra.cache.readList(key).where((e) => e['notification_id'] == id).firstOrNull;
      if (row != null) return AppNotification.fromJson(row);
    }
    return null;
  }

  Future<void> _patchCachedNotif(AppNotification n) async {
    for (final key in infra.cache.keys.where((k) => k.startsWith('notifications:'))) {
      if (infra.cache.readList(key).any((e) => e['notification_id'] == n.id)) {
        await infra.cache.upsertInList(key, n.toJson(), 'notification_id');
      }
    }
  }
}

class OfflineAnomalyRepository extends _OfflineBase implements AnomalyRepository {
  OfflineAnomalyRepository(this._online, super.infra, super.sync);
  final AnomalyRepository _online;

  @override
  Future<List<AnomalyReport>> byCommittee(String committeeId) => readList(
      _kAnomalies(committeeId), () => _online.byCommittee(committeeId), (a) => a.toJson(), AnomalyReport.fromJson);

  @override
  Future<AnomalyReport> report(AnomalyReport anomaly) => mutate(
        opType: 'anomaly_reports.report',
        payload: anomaly.toJson(),
        onlineCall: () => _online.report(anomaly),
        toJson: (a) => a.toJson(),
        optimistic: anomaly,
        cacheKeys: [_kAnomalies(anomaly.committeeId)],
        idField: 'anomaly_id',
      );

  @override
  Future<AnomalyReport> markAttended({required String anomalyId, required String byUserId}) async {
    if (infra.connectivity.isOnline) {
      try {
        final saved = await _online.markAttended(anomalyId: anomalyId, byUserId: byUserId).timeout(_timeout);
        await _patchCached(saved);
        unawaited(sync.flush());
        return saved;
      } catch (e) {
        if (!isOfflineError(e)) rethrow;
      }
    }
    final cached = _findCached(anomalyId);
    final attended = cached?.attend(byUserId: byUserId);
    await infra.queue.add(SyncOp(
      id: newId(),
      type: 'anomaly_reports.attend',
      payload: {'anomaly_id': anomalyId, 'by_user_id': byUserId},
      createdAt: DateTime.now(),
    ));
    if (attended != null) await _patchCached(attended);
    return attended ??
        AnomalyReport(id: anomalyId, committeeId: '', reporterName: '', failureType: '', address: '', status: 'attended');
  }

  AnomalyReport? _findCached(String id) {
    for (final key in infra.cache.keys.where((k) => k.startsWith('anomalies:'))) {
      final row = infra.cache.readList(key).where((e) => e['anomaly_id'] == id).firstOrNull;
      if (row != null) return AnomalyReport.fromJson(row);
    }
    return null;
  }

  Future<void> _patchCached(AnomalyReport a) async {
    for (final key in infra.cache.keys.where((k) => k.startsWith('anomalies:'))) {
      if (infra.cache.readList(key).any((e) => e['anomaly_id'] == a.id)) {
        await infra.cache.upsertInList(key, a.toJson(), 'anomaly_id');
      }
    }
  }
}

/// Reproduce la cola de operaciones pendientes contra los repos reales cuando
/// hay conexión. Se invoca al recuperar señal, al arrancar y de forma oportunista
/// tras cualquier llamada online exitosa.
class SyncRunner {
  SyncRunner({
    required this.infra,
    required this.committee,
    required this.member,
    required this.payment,
    required this.receipt,
    required this.expense,
    required this.announcement,
    required this.notification,
    required this.anomaly,
  });

  final OfflineInfra infra;
  final CommitteeRepository committee;
  final MemberRepository member;
  final PaymentRepository payment;
  final ReceiptRepository receipt;
  final ExpenseRepository expense;
  final AnnouncementRepository announcement;
  final NotificationRepository notification;
  final AnomalyRepository anomaly;

  bool _running = false;

  /// Número de operaciones pendientes (para indicadores en la UI).
  int get pendingCount => infra.queue.length;

  Future<void> flush() async {
    if (_running) return;
    _running = true;
    try {
      for (final op in infra.queue.all()) {
        try {
          await _dispatch(op);
          await infra.queue.remove(op.id);
        } catch (e) {
          if (isOfflineError(e)) break; // seguimos sin señal: reintentar luego
          // Error permanente (servidor/validación): descartar para no atascar la cola.
          await infra.queue.remove(op.id);
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _dispatch(SyncOp op) async {
    final p = op.payload;
    switch (op.type) {
      case 'committee_members.add':
        await member.add(Member.fromJson(p));
      case 'committee_members.update':
        await member.update(Member.fromJson(p));
      case 'payments.register':
        await payment.register(Payment.fromJson(p));
      case 'payments.cancel':
        await payment.cancel(
            paymentId: p['payment_id'] as String, reason: p['reason'] as String, byUserId: p['by_user_id'] as String);
      case 'receipts.create':
        await receipt.create(Receipt.fromJson(p));
      case 'receipts.acknowledge':
        await receipt.acknowledge(receiptId: p['receipt_id'] as String, byUserId: p['by_user_id'] as String);
      case 'expenses.add':
        await expense.add(Expense.fromJson(p));
      case 'announcements.create':
        await announcement.create(Announcement.fromJson(p));
      case 'announcement_reads.markRead':
        await announcement.markRead(
            announcementId: p['announcement_id'] as String,
            committeeId: p['committee_id'] as String,
            userId: p['user_id'] as String);
      case 'notifications.create':
        await notification.create(AppNotification.fromJson(p));
      case 'notifications.markRead':
        await notification.markRead(p['notification_id'] as String);
      case 'anomaly_reports.report':
        await anomaly.report(AnomalyReport.fromJson(p));
      case 'anomaly_reports.attend':
        await anomaly.markAttended(anomalyId: p['anomaly_id'] as String, byUserId: p['by_user_id'] as String);
    }
  }
}
