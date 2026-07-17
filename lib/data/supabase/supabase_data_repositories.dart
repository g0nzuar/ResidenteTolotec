import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ids.dart';
import '../../models/announcement.dart';
import '../../models/anomaly_report.dart';
import '../../models/app_notification.dart';
import '../../models/bug_report.dart';
import '../../models/catalog_entry.dart';
import '../../models/committee.dart';
import '../../models/contract.dart';
import '../../models/failure_type.dart';
import '../../models/finance_summary.dart';
import '../../models/enums.dart';
import '../../models/expense.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/receipt.dart';
import '../../models/room.dart';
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

/// Formatea una fecha de calendario como 'YYYY-MM-DD' (columna Postgres `date`),
/// sin zona horaria para no correrse un día en offsets negativos como México.
String _dateStr(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class SupabaseCommitteeRepository implements CommitteeRepository {
  SupabaseCommitteeRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Committee>> committeesForUser(String userId) async {
    // Oculta los inmuebles archivados (baja lógica).
    final rows = await _client
        .from('committees')
        .select()
        .eq('admin_id', userId)
        .isFilter('archived_at', null);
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

  @override
  Future<void> archive(String committeeId) async {
    await _client
        .from('committees')
        .update({'archived_at': DateTime.now().toUtc().toIso8601String()})
        .eq('committee_id', committeeId);
  }

  @override
  Future<void> delete(String committeeId) async {
    await _client.from('committees').delete().eq('committee_id', committeeId);
  }

  @override
  Future<FinanceSummary> financeSummary(String committeeId) async {
    // Agregado (nunca pagos individuales de otros residentes): RPC security
    // definer que valida membresía + `share_finances` internamente (migración
    // 068). Si no aplica, devuelve recaudado = 0 sin filas de detalle.
    final rows = await _client.rpc('committee_finance_summary', params: {'cid': committeeId}) as List;
    final row = rows.isEmpty ? const <String, dynamic>{} : rows.first as Map<String, dynamic>;
    // Los gastos sí se listan por fila: RLS (`expenses_member_select_if_shared`)
    // los abre al residente solo cuando `share_finances = true`.
    final expenseRows =
        await _client.from('expenses').select().eq('committee_id', committeeId).order('expense_date', ascending: false);
    return FinanceSummary(
      recaudado: (row['recaudado'] as num?)?.toDouble() ?? 0,
      expenses: expenseRows.map(Expense.fromJson).toList(),
      desde: row['desde'] is String ? DateTime.tryParse(row['desde'] as String) : null,
      hasta: row['hasta'] is String ? DateTime.tryParse(row['hasta'] as String) : null,
    );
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
  Future<Map<String, int>> memberCountsByCommittee() async {
    // Super usuario: el RLS le deja ver todo el padrón. Una sola consulta,
    // agrupada en cliente (volumen pequeño).
    final rows = await _client.from('committee_members').select('committee_id');
    final counts = <String, int>{};
    for (final r in rows as List) {
      final cid = (r as Map<String, dynamic>)['committee_id'] as String?;
      if (cid != null) counts[cid] = (counts[cid] ?? 0) + 1;
    }
    return counts;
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

  @override
  Future<Member> changeBilling({
    required Member member,
    required double newAmount,
    required BillingFrequency frequency,
    required DateTime nextDueDate,
    DateTime? endDate,
    required String byUserId,
    String? reason,
  }) async {
    // Audit trail: primero el cambio en tariff_history (el trigger notifica al
    // residente porque lleva member_id).
    final change = TariffChange(
      id: newId(),
      committeeId: member.committeeId,
      memberId: member.id,
      oldAmount: member.billingAmount ?? 0,
      newAmount: newAmount,
      changedById: byUserId,
      reason: reason,
    );
    await _client.from('tariff_history').insert(_insertable(change.toJson()));

    // Update EXPLÍCITO (no _insertable): permite fijar billing_end_date a null.
    final row = await _client
        .from('committee_members')
        .update({
          'billing_amount': newAmount,
          'billing_frequency': frequency.value,
          'next_due_date': _dateStr(nextDueDate),
          'billing_end_date': endDate == null ? null : _dateStr(endDate),
        })
        .eq('member_id', member.id)
        .select()
        .single();
    return Member.fromJson(row);
  }

  @override
  Future<List<TariffChange>> billingHistory(String memberId) async {
    final rows = await _client
        .from('tariff_history')
        .select()
        .eq('member_id', memberId)
        .order('created_at', ascending: false);
    return rows.map(TariffChange.fromJson).toList();
  }

  @override
  Future<Member> assignRoom({required Member member, String? roomId}) async {
    // Update EXPLÍCITO (no _insertable): permite fijar room_id a null (desasignar).
    final row = await _client
        .from('committee_members')
        .update({'room_id': roomId})
        .eq('member_id', member.id)
        .select()
        .single();
    return Member.fromJson(row);
  }
}

class SupabaseRoomRepository implements RoomRepository {
  SupabaseRoomRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Room>> byCommittee(String committeeId) async {
    final rows = await _client
        .from('rooms')
        .select()
        .eq('committee_id', committeeId)
        .order('name', ascending: true);
    return rows.map(Room.fromJson).toList();
  }

  @override
  Future<Room> add(Room room) async {
    final row = await _client.from('rooms').insert(_insertable(room.toJson())).select().single();
    return Room.fromJson(row);
  }

  @override
  Future<void> delete(String roomId) async {
    // La FK `committee_members.room_id ... on delete set null` desasigna sola.
    await _client.from('rooms').delete().eq('room_id', roomId);
  }
}

class SupabaseCatalogRepository implements CatalogRepository {
  SupabaseCatalogRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<CatalogEntry>> paymentMethods() async {
    final rows = await _client.from('payment_methods').select().order('sort_order', ascending: true);
    return rows.map(CatalogEntry.fromJson).toList();
  }

  @override
  Future<List<CatalogEntry>> expenseCategories() async {
    final rows = await _client.from('expense_categories').select().order('sort_order', ascending: true);
    return rows.map(CatalogEntry.fromJson).toList();
  }

  @override
  Future<CatalogEntry> upsertPaymentMethod(CatalogEntry entry) async {
    final row = await _client.from('payment_methods').upsert(entry.toJson()).select().single();
    return CatalogEntry.fromJson(row);
  }

  @override
  Future<CatalogEntry> upsertExpenseCategory(CatalogEntry entry) async {
    final row = await _client.from('expense_categories').upsert(entry.toJson()).select().single();
    return CatalogEntry.fromJson(row);
  }
}

class SupabaseFailureTypeRepository implements FailureTypeRepository {
  SupabaseFailureTypeRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<FailureType>> all() async {
    final rows = await _client.from('failure_types').select().order('sort_order', ascending: true);
    return rows.map(FailureType.fromJson).toList();
  }

  @override
  Future<FailureType> add(FailureType type) async {
    final row = await _client.from('failure_types').insert(_insertable(type.toJson())).select().single();
    return FailureType.fromJson(row);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('failure_types').delete().eq('id', id);
  }
}

class SupabaseContractRepository implements ContractRepository {
  SupabaseContractRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Contract>> byMember(String memberId) async {
    final rows = await _client
        .from('contracts')
        .select()
        .eq('member_id', memberId)
        .order('created_at', ascending: false);
    return rows.map(Contract.fromJson).toList();
  }

  @override
  Future<Contract> upload({
    required String committeeId,
    required String memberId,
    required String uploadedById,
    required Uint8List bytes,
    required String fileExt,
  }) async {
    // Carpeta = member_id (lo exige el RLS del bucket privado `contracts`).
    final path = '$memberId/${newId()}.$fileExt';
    final contentType = fileExt == 'png' ? 'image/png' : 'image/jpeg';
    await _client.storage.from('contracts').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    final contract = Contract(
      id: newId(),
      committeeId: committeeId,
      memberId: memberId,
      storagePath: path,
      uploadedById: uploadedById,
    );
    final row = await _client.from('contracts').insert(_insertable(contract.toJson())).select().single();
    return Contract.fromJson(row);
  }

  @override
  Future<String> signedUrl(String storagePath) =>
      _client.storage.from('contracts').createSignedUrl(storagePath, 3600);

  @override
  Future<void> delete(Contract contract) async {
    // Al borrar se limpia el objeto de Storage (mismo criterio que INE).
    await _client.storage.from('contracts').remove([contract.storagePath]);
    await _client.from('contracts').delete().eq('contract_id', contract.id);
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
        name: (name != null && name.isNotEmpty) ? name : 'Residente',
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

class SupabaseBugReportRepository implements BugReportRepository {
  SupabaseBugReportRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<BugReport> report(BugReport report, {Uint8List? screenshot}) async {
    String? path;
    if (screenshot != null) {
      // Carpeta = reporter_id, mismo patrón que el bucket 'ine'.
      path = '${report.reporterId}/${newId()}.jpg';
      await _client.storage.from('bug_reports').uploadBinary(
            path,
            screenshot,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
    }
    final withPath = path == null ? report : BugReport.fromJson({...report.toJson(), 'screenshot_path': path});
    final row = await _client.from('bug_reports').insert(_insertable(withPath.toJson())).select().single();
    return BugReport.fromJson(row);
  }

  @override
  Future<List<BugReport>> all() async {
    // El RLS deja ver todos los reportes solo al Superadmin.
    final rows = await _client
        .from('bug_reports')
        .select()
        .order('status', ascending: true)
        .order('created_at', ascending: false);
    return rows.map(BugReport.fromJson).toList();
  }

  @override
  Future<void> markAttended({required String bugReportId, required String byUserId}) async {
    await _client.from('bug_reports').update({
      'status': 'attended',
      'attended_by_id': byUserId,
      'attended_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('bug_report_id', bugReportId);
  }

  @override
  Future<String> screenshotSignedUrl(String path) =>
      _client.storage.from('bug_reports').createSignedUrl(path, 3600);
}
