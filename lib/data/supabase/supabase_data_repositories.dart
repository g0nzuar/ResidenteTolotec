import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ids.dart';
import '../../models/announcement.dart';
import '../../models/anomaly_report.dart';
import '../../models/app_notification.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../models/expense.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/receipt.dart';
import '../../models/tariff_change.dart';
import '../repositories/repositories.dart';

/// Implementaciones reales de los repositorios de datos contra Supabase
/// (Postgres + RLS). Se activan con `--dart-define=USE_SUPABASE=true` desde
/// [repository_providers]. La UI y la lógica de la app no cambian: dependen solo
/// de las interfaces de [repositories.dart].
///
/// Notas de diseño:
///  - Las llaves de los modelos (snake_case) coinciden con las columnas; al
///    insertar se quitan los valores null para respetar los DEFAULT del servidor
///    (ver [_insertable]).
///  - El RLS ya está aplicado (migraciones 006-008): admin = `admin_id`,
///    miembro = admin/vocal/vecino del comité, super usuario = flag global.
///  - El acuse de recibo NO inserta la notificación al tesorero desde el cliente
///    (un vecino no puede escribir notificaciones de otro usuario); lo hace un
///    trigger server-side (migración 009).

/// Quita las claves con valor null de un mapa para insertarlo: así las columnas
/// con DEFAULT (ej. `created_at`, ids del servidor) toman su valor por defecto.
Map<String, dynamic> _insertable(Map<String, dynamic> json) =>
    Map<String, dynamic>.from(json)..removeWhere((_, v) => v == null);

class SupabaseCommitteeRepository implements CommitteeRepository {
  SupabaseCommitteeRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Committee>> committeesForUser(String userId) async {
    final rows = await _client.from('committees').select().eq('admin_id', userId);
    return rows.map(Committee.fromJson).toList();
  }

  @override
  Future<List<Committee>> all() async {
    final rows = await _client.from('committees').select();
    return rows.map(Committee.fromJson).toList();
  }

  @override
  Future<Committee?> byId(String committeeId) async {
    final row = await _client.from('committees').select().eq('committee_id', committeeId).maybeSingle();
    return row == null ? null : Committee.fromJson(row);
  }

  @override
  Future<Committee> create(Committee committee) async {
    final row = await _client.from('committees').insert(_insertable(committee.toJson())).select().single();
    return Committee.fromJson(row);
  }

  @override
  Future<Committee> update(Committee committee) async {
    final row = await _client
        .from('committees')
        .update(_insertable(committee.toJson()))
        .eq('committee_id', committee.id)
        .select()
        .single();
    return Committee.fromJson(row);
  }

  @override
  Future<Committee> changeTariff({
    required Committee committee,
    required double newAmount,
    required BillingFrequency frequency,
    required String byUserId,
    String? reason,
  }) async {
    // Audit trail: primero se registra el cambio en tariff_history.
    final change = TariffChange(
      id: newId(),
      committeeId: committee.id,
      oldAmount: committee.tariffAmount,
      newAmount: newAmount,
      changedById: byUserId,
      reason: reason,
    );
    await _client.from('tariff_history').insert(_insertable(change.toJson()));

    final updated = committee.copyWith(tariffAmount: newAmount, billingFrequency: frequency);
    await _client.from('committees').update({
      'tariff_per_month': newAmount,
      'billing_frequency': frequency.value,
    }).eq('committee_id', committee.id);
    return updated;
  }

  @override
  Future<List<TariffChange>> tariffHistory(String committeeId) async {
    final rows = await _client
        .from('tariff_history')
        .select()
        .eq('committee_id', committeeId)
        .order('created_at', ascending: false);
    return rows.map(TariffChange.fromJson).toList();
  }
}

class SupabaseMemberRepository implements MemberRepository {
  SupabaseMemberRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Member>> byCommittee(String committeeId) async {
    final rows = await _client
        .from('committee_members')
        .select()
        .eq('committee_id', committeeId)
        .order('service_number', ascending: true);
    return rows.map(Member.fromJson).toList();
  }

  @override
  Future<Member> add(Member member) async {
    final row = await _client.from('committee_members').insert(_insertable(member.toJson())).select().single();
    return Member.fromJson(row);
  }

  @override
  Future<Member> update(Member member) async {
    final row = await _client
        .from('committee_members')
        .update(_insertable(member.toJson()))
        .eq('member_id', member.id)
        .select()
        .single();
    return Member.fromJson(row);
  }
}

class SupabasePaymentRepository implements PaymentRepository {
  SupabasePaymentRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Payment>> byCommittee(String committeeId, {String? monthCovered}) async {
    var query = _client.from('payments').select().eq('committee_id', committeeId);
    if (monthCovered != null) query = query.eq('month_covered', monthCovered);
    final rows = await query;
    return rows.map(Payment.fromJson).toList();
  }

  @override
  Future<List<Payment>> byMember(String memberId) async {
    final rows = await _client.from('payments').select().eq('member_id', memberId);
    return rows.map(Payment.fromJson).toList();
  }

  @override
  Future<List<Payment>> all() async {
    final rows = await _client.from('payments').select().order('payment_date', ascending: false);
    return rows.map(Payment.fromJson).toList();
  }

  @override
  Future<Payment> register(Payment payment) async {
    // En modo online el pago queda sincronizado al insertarse.
    final row = _insertable(payment.toJson())..['synced_at'] = DateTime.now().toUtc().toIso8601String();
    final inserted = await _client.from('payments').insert(row).select().single();
    return Payment.fromJson(inserted);
  }

  @override
  Future<Payment> cancel({
    required String paymentId,
    required String reason,
    required String byUserId,
  }) async {
    // Audit trail: el pago no se borra, se marca anulado con motivo y autor.
    final row = await _client
        .from('payments')
        .update({
          'is_cancelled': true,
          'cancellation_reason': reason,
          'cancelled_by_id': byUserId,
        })
        .eq('payment_id', paymentId)
        .select()
        .single();
    return Payment.fromJson(row);
  }
}

class SupabaseReceiptRepository implements ReceiptRepository {
  SupabaseReceiptRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Receipt>> byMember(String memberId) async {
    final rows = await _client.from('receipts').select().eq('member_id', memberId);
    return rows.map(Receipt.fromJson).toList();
  }

  @override
  Future<Receipt?> byPayment(String paymentId) async {
    final row = await _client.from('receipts').select().eq('payment_id', paymentId).maybeSingle();
    return row == null ? null : Receipt.fromJson(row);
  }

  @override
  Future<Receipt> create(Receipt receipt) async {
    final row = await _client.from('receipts').insert(_insertable(receipt.toJson())).select().single();
    return Receipt.fromJson(row);
  }

  @override
  Future<Receipt> acknowledge({required String receiptId, required String byUserId}) async {
    // El vecino solo actualiza el recibo; la notificación al tesorero la genera
    // el trigger trg_receipt_acknowledged (migración 009).
    final row = await _client
        .from('receipts')
        .update({
          'acknowledged_at': DateTime.now().toUtc().toIso8601String(),
          'acknowledged_by_id': byUserId,
        })
        .eq('receipt_id', receiptId)
        .select()
        .single();
    return Receipt.fromJson(row);
  }
}

class SupabaseExpenseRepository implements ExpenseRepository {
  SupabaseExpenseRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Expense>> byCommittee(String committeeId) async {
    final rows = await _client
        .from('expenses')
        .select()
        .eq('committee_id', committeeId)
        .order('expense_date', ascending: false);
    return rows.map(Expense.fromJson).toList();
  }

  @override
  Future<Expense> add(Expense expense) async {
    final row = await _client.from('expenses').insert(_insertable(expense.toJson())).select().single();
    return Expense.fromJson(row);
  }
}

class SupabaseAnnouncementRepository implements AnnouncementRepository {
  SupabaseAnnouncementRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Announcement>> byCommittee(String committeeId) async {
    final rows = await _client
        .from('announcements')
        .select()
        .eq('committee_id', committeeId)
        .eq('is_active', true)
        .order('created_at', ascending: false);
    // Devuelve todos los activos (incluidos los vencidos); la UI muestra los
    // vigentes + solo los últimos 5 vencidos (announcementsForDisplay).
    return rows.map(Announcement.fromJson).toList();
  }

  @override
  Future<Announcement> create(Announcement announcement) async {
    final row = await _client.from('announcements').insert(_insertable(announcement.toJson())).select().single();
    return Announcement.fromJson(row);
  }

  @override
  Future<void> markRead({
    required String announcementId,
    required String committeeId,
    required String userId,
  }) async {
    await _client.from('announcement_reads').upsert({
      'announcement_id': announcementId,
      'committee_id': committeeId,
      'user_id': userId,
      'read_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<Set<String>> readAnnouncementIds(String userId) async {
    final rows = await _client.from('announcement_reads').select('announcement_id').eq('user_id', userId);
    return rows.map((r) => r['announcement_id'] as String).toSet();
  }
}

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<AppNotification>> forUser(String userId) async {
    final rows = await _client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return rows.map(AppNotification.fromJson).toList();
  }

  @override
  Future<AppNotification> create(AppNotification notification) async {
    final row = await _client.from('notifications').insert(_insertable(notification.toJson())).select().single();
    return AppNotification.fromJson(row);
  }

  @override
  Future<AppNotification> markRead(String notificationId) async {
    final row = await _client
        .from('notifications')
        .update({'is_read': true, 'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('notification_id', notificationId)
        .select()
        .single();
    return AppNotification.fromJson(row);
  }

  @override
  Future<List<NotificationReceipt>> announcementReads({
    required String committeeId,
    required String announcementId,
  }) async {
    // Recipientes = vecinos del padrón CON cuenta de app; cruzamos con quién ya
    // marcó este aviso como visto (tabla announcement_reads). El RLS deja al
    // tesorero/vocal leer ambas tablas de su comité.
    final members = await _client
        .from('committee_members')
        .select('name, user_id')
        .eq('committee_id', committeeId)
        .not('user_id', 'is', null);
    final reads = await _client
        .from('announcement_reads')
        .select('user_id, read_at')
        .eq('announcement_id', announcementId);
    final readAt = <String, String?>{
      for (final r in reads) r['user_id'] as String: r['read_at'] as String?,
    };
    return members.map((m) {
      final uid = m['user_id'] as String;
      final has = readAt.containsKey(uid);
      final name = (m['name'] as String?)?.trim();
      return NotificationReceipt(
        name: (name != null && name.isNotEmpty) ? name : 'Vecino',
        isRead: has,
        readAt: has && readAt[uid] is String ? DateTime.tryParse(readAt[uid]!) : null,
      );
    }).toList();
  }
}

class SupabaseAnomalyRepository implements AnomalyRepository {
  SupabaseAnomalyRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<AnomalyReport> report(AnomalyReport anomaly) async {
    final row = await _client.from('anomaly_reports').insert(_insertable(anomaly.toJson())).select().single();
    return AnomalyReport.fromJson(row);
  }

  @override
  Future<List<AnomalyReport>> byCommittee(String committeeId) async {
    // Pendientes primero (status asc: 'attended' > 'pending'), luego recientes.
    final rows = await _client
        .from('anomaly_reports')
        .select()
        .eq('committee_id', committeeId)
        .order('status', ascending: true)
        .order('created_at', ascending: false);
    return rows.map(AnomalyReport.fromJson).toList();
  }

  @override
  Future<AnomalyReport> markAttended({required String anomalyId, required String byUserId}) async {
    final row = await _client
        .from('anomaly_reports')
        .update({
          'status': 'attended',
          'attended_by_id': byUserId,
          'attended_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('anomaly_id', anomalyId)
        .select()
        .single();
    return AnomalyReport.fromJson(row);
  }
}
