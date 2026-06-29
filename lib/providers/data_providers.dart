import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/announcement.dart';
import '../models/anomaly_report.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/committee.dart';
import '../models/enums.dart';
import '../models/expense.dart';
import '../models/join_request.dart';
import '../models/legal_document.dart';
import '../models/meeting.dart';
import '../models/member.dart';
import '../models/payment.dart';
import '../models/receipt.dart';
import '../models/staff_profile.dart';
import '../models/tariff_change.dart';
import 'repository_providers.dart';
import 'session_providers.dart';

/// Id del comité activo del usuario en sesión.
final activeCommitteeIdProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider)?.activeCommitteeId,
);

/// Vecinos del comité activo. Se invalida tras registrar un pago para refrescar
/// la clasificación PAGADOS | MOROSOS.
final membersProvider = FutureProvider.autoDispose<List<Member>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(memberRepositoryProvider).byCommittee(committeeId);
});

/// Pagos del comité activo (no anulados) — base del "cobrado este mes".
final committeePaymentsProvider = FutureProvider.autoDispose<List<Payment>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  final all = await ref.watch(paymentRepositoryProvider).byCommittee(committeeId);
  return all.where((p) => !p.isCancelled).toList();
});

/// Pagos de un vecino concreto (historial en su detalle).
final memberPaymentsProvider =
    FutureProvider.autoDispose.family<List<Payment>, String>((ref, memberId) async {
  return ref.watch(paymentRepositoryProvider).byMember(memberId);
});

/// Miembros (padrón) de un comité por id — para la vista del super usuario.
final membersByCommitteeProvider =
    FutureProvider.autoDispose.family<List<Member>, String>((ref, committeeId) async {
  return ref.watch(memberRepositoryProvider).byCommittee(committeeId);
});

/// Avisos visibles del comité activo (dashboard).
final announcementsProvider = FutureProvider.autoDispose<List<Announcement>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(announcementRepositoryProvider).byCommittee(committeeId);
});

/// Gastos del comité activo.
final expensesProvider = FutureProvider.autoDispose<List<Expense>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(expenseRepositoryProvider).byCommittee(committeeId);
});

/// DEMO: vecino "en sesión" para previsualizar el rol Vecino (primer miembro
/// del comité). Con Supabase será el `member` ligado al usuario autenticado.
final previewMemberProvider = FutureProvider.autoDispose<Member?>((ref) async {
  final members = await ref.watch(membersProvider.future);
  return members.isEmpty ? null : members.first;
});

/// Recibos de un vecino (su pantalla "Mis pagos").
final memberReceiptsProvider =
    FutureProvider.autoDispose.family<List<Receipt>, String>((ref, memberId) async {
  return ref.watch(receiptRepositoryProvider).byMember(memberId);
});

/// Historial de cambios de tarifa del comité activo (para la asamblea).
final tariffHistoryProvider = FutureProvider.autoDispose<List<TariffChange>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(committeeRepositoryProvider).tariffHistory(committeeId);
});

/// Comités del tesorero en sesión (multi-tenant: puede tener varios).
final myCommitteesProvider = FutureProvider.autoDispose<List<Committee>>((ref) async {
  final user = ref.watch(sessionProvider);
  if (user == null) return const [];
  return ref.watch(committeeRepositoryProvider).committeesForUser(user.id);
});

/// Todos los comités (auditoría global del super usuario).
final allCommitteesProvider = FutureProvider.autoDispose<List<Committee>>((ref) async {
  return ref.watch(committeeRepositoryProvider).all();
});

/// Todos los pagos (auditoría global del super usuario).
final allPaymentsProvider = FutureProvider.autoDispose<List<Payment>>((ref) async {
  return ref.watch(paymentRepositoryProvider).all();
});

/// Todas las cuentas (administración de perfiles del super usuario).
final allUsersProvider = FutureProvider.autoDispose<List<AppUser>>((ref) async {
  return ref.watch(authRepositoryProvider).listAllUsers();
});

/// Cuentas con INE pendiente de revisión (badge del super usuario).
final pendingInesCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(allUsersProvider).maybeWhen(
        data: (users) => users.where((u) => u.ineStatus == IdentityStatus.pending).length,
        orElse: () => 0,
      );
});

/// Comités sin verificar (badge del super usuario).
final pendingCommitteesCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(allCommitteesProvider).maybeWhen(
        data: (committees) => committees.where((c) => !c.isVerified).length,
        orElse: () => 0,
      );
});

/// Los 3 textos legales vigentes (Términos/Privacidad/Contrato).
final legalDocumentsProvider = FutureProvider.autoDispose<List<LegalDocument>>((ref) async {
  return ref.watch(authRepositoryProvider).legalDocuments();
});

/// ¿El usuario en sesión ya aceptó los textos legales? Gate de primer login.
final legalAcceptedProvider = FutureProvider.autoDispose<bool>((ref) async {
  final user = ref.watch(sessionProvider);
  if (user == null) return true;
  return ref.watch(authRepositoryProvider).hasAcceptedLegal(user.id);
});

/// Staff (tesorero/vocal) del comité activo, con badge de INE — lo ve el vecino.
final committeeStaffProvider = FutureProvider.autoDispose<List<StaffProfile>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(authRepositoryProvider).committeeStaff(committeeId);
});

/// Descubrir comités (vecino) filtrando por estado/búsqueda.
final discoverCommitteesProvider = FutureProvider.autoDispose
    .family<List<DiscoverableCommittee>, ({String? state, String? search})>((ref, args) async {
  return ref.watch(authRepositoryProvider).discoverCommittees(state: args.state, search: args.search);
});

/// Comités a los que el vecino en sesión ya pertenece (para cambiar de comité).
final myMemberCommitteesProvider = FutureProvider.autoDispose<List<Committee>>((ref) async {
  final user = ref.watch(sessionProvider);
  if (user == null) return const [];
  return ref.watch(authRepositoryProvider).myMemberCommittees();
});

/// Solicitudes de ingreso pendientes del comité activo (vista del staff).
final pendingJoinRequestsProvider = FutureProvider.autoDispose<List<JoinRequest>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(authRepositoryProvider).pendingJoinRequests(committeeId);
});

/// Conteo de solicitudes pendientes (badge del staff).
final pendingJoinRequestsCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(pendingJoinRequestsProvider).maybeWhen(data: (l) => l.length, orElse: () => 0);
});

/// Reuniones del comité activo (activas primero).
final committeeMeetingsProvider = FutureProvider.autoDispose<List<Meeting>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(authRepositoryProvider).meetingsForCommittee(committeeId);
});

/// Notificaciones del usuario en sesión (incluye acuses recibidos por el admin).
final myNotificationsProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  final user = ref.watch(sessionProvider);
  if (user == null) return const [];
  return ref.watch(notificationRepositoryProvider).forUser(user.id);
});

/// Reportes de anomalías del comité activo (vista del tesorero/vocal).
final committeeAnomaliesProvider = FutureProvider.autoDispose<List<AnomalyReport>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(anomalyRepositoryProvider).byCommittee(committeeId);
});

/// Número de anomalías PENDIENTES (para el contador rojo del staff).
final pendingAnomaliesCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(committeeAnomaliesProvider).maybeWhen(
        data: (list) => list.where((a) => !a.isAttended).length,
        orElse: () => 0,
      );
});

/// Acuses de lectura de un aviso (quién se dio por enterado). Vista del tesorero/vocal.
final announcementReadsProvider = FutureProvider.autoDispose
    .family<List<NotificationReceipt>, ({String committeeId, String announcementId})>((ref, args) async {
  return ref.watch(notificationRepositoryProvider).announcementReads(
        committeeId: args.committeeId,
        announcementId: args.announcementId,
      );
});

/// Ids de los avisos que el usuario en sesión ya marcó como vistos.
final myAnnouncementReadIdsProvider = FutureProvider.autoDispose<Set<String>>((ref) async {
  final user = ref.watch(sessionProvider);
  if (user == null) return <String>{};
  return ref.watch(announcementRepositoryProvider).readAnnouncementIds(user.id);
});

/// Anomalías que reportó el vecino en sesión (su listado, con estado). Bajo RLS
/// un vecino solo ve las suyas; aun así filtramos por su ficha por seguridad.
final myReportedAnomaliesProvider = FutureProvider.autoDispose<List<AnomalyReport>>((ref) async {
  final member = await ref.watch(previewMemberProvider.future);
  if (member == null) return const [];
  final all = await ref.watch(committeeAnomaliesProvider.future);
  return all.where((a) => a.memberId == member.id).toList();
});
