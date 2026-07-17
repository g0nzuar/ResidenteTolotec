import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/announcement.dart';
import '../models/anomaly_report.dart';
import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/bug_report.dart';
import '../models/catalog_entry.dart';
import '../models/committee.dart';
import '../models/contract.dart';
import '../models/enums.dart';
import '../models/expense.dart';
import '../models/failure_type.dart';
import '../models/finance_summary.dart';
import '../models/join_request.dart';
import '../models/legal_document.dart';
import '../models/meeting.dart';
import '../models/member.dart';
import '../models/payment.dart';
import '../models/receipt.dart';
import '../models/room.dart';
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

/// Historial de cambios de CUOTA de un residente (para su ficha/estado de cuenta).
final memberBillingHistoryProvider =
    FutureProvider.autoDispose.family<List<TariffChange>, String>((ref, memberId) async {
  return ref.watch(memberRepositoryProvider).billingHistory(memberId);
});

/// Imágenes del contrato de un residente (bucket privado `contracts`).
final memberContractsProvider =
    FutureProvider.autoDispose.family<List<Contract>, String>((ref, memberId) async {
  return ref.watch(contractRepositoryProvider).byMember(memberId);
});

/// URL firmada y temporal para mostrar una imagen de contrato (por ruta de Storage).
final contractSignedUrlProvider =
    FutureProvider.autoDispose.family<String, String>((ref, storagePath) async {
  return ref.watch(contractRepositoryProvider).signedUrl(storagePath);
});

/// Catálogo de HABITACIONES del inmueble activo (rentas). Lo administra el staff
/// y sirve para asignar una habitación a cada residente. Como es lectura del
/// mismo inmueble, también aplica para el residente (ve su habitación).
final roomsProvider = FutureProvider.autoDispose<List<Room>>((ref) async {
  final committeeId = ref.watch(activeCommitteeIdProvider);
  if (committeeId == null) return const [];
  return ref.watch(roomRepositoryProvider).byCommittee(committeeId);
});

/// Comités del tesorero en sesión (multi-tenant: puede tener varios).
final myCommitteesProvider = FutureProvider.autoDispose<List<Committee>>((ref) async {
  final user = ref.watch(sessionProvider);
  if (user == null) return const [];
  return ref.watch(committeeRepositoryProvider).committeesForUser(user.id);
});

/// TODOS los residentes de TODOS los inmuebles del administrador, cada uno con
/// su inmueble y el nombre de su habitación — alimenta el directorio global de
/// residentes con sus filtros. Consulta los inmuebles en paralelo (cada lectura
/// usa su caché offline).
final allMyMembersProvider =
    FutureProvider.autoDispose<List<(Member, Committee, String?)>>((ref) async {
  final committees = await ref.watch(myCommitteesProvider.future);
  final memberRepo = ref.watch(memberRepositoryProvider);
  final roomRepo = ref.watch(roomRepositoryProvider);
  final lists = await Future.wait(committees.map((c) => memberRepo.byCommittee(c.id)));
  final roomLists = await Future.wait(committees.map((c) => roomRepo.byCommittee(c.id)));
  final roomNames = {
    for (final rooms in roomLists)
      for (final r in rooms) r.id: r.name,
  };
  return [
    for (var i = 0; i < committees.length; i++)
      for (final m in lists[i]) (m, committees[i], roomNames[m.roomId]),
  ];
});

/// Balance (ingresos − gastos) de un inmueble, para el resumen "Balance por
/// inmueble" del reporte. Ingresos = pagos no anulados; gastos = gastos del inmueble.
class CommitteeBalance {
  const CommitteeBalance({required this.committee, required this.ingresos, required this.gastos});
  final Committee committee;
  final double ingresos;
  final double gastos;
  double get saldo => ingresos - gastos;
}

/// Balance de cada inmueble del administrador (resumen del reporte). Consulta los
/// inmuebles en paralelo; con Supabase cada lectura usa su caché offline.
final committeeBalancesProvider = FutureProvider.autoDispose<List<CommitteeBalance>>((ref) async {
  final committees = await ref.watch(myCommitteesProvider.future);
  final paymentRepo = ref.watch(paymentRepositoryProvider);
  final expenseRepo = ref.watch(expenseRepositoryProvider);
  return Future.wait(committees.map((c) async {
    final payments = await paymentRepo.byCommittee(c.id);
    final expenses = await expenseRepo.byCommittee(c.id);
    final ingresos = payments.where((p) => !p.isCancelled).fold<double>(0, (s, p) => s + p.amount);
    final gastos = expenses.fold<double>(0, (s, e) => s + e.amount);
    return CommitteeBalance(committee: c, ingresos: ingresos, gastos: gastos);
  }));
});

/// TODOS los pagos (no anulados) de TODOS los inmuebles del administrador, cada
/// uno con su inmueble — alimenta el armador de reportes. Mismo patrón que
/// [committeeBalancesProvider]: consulta los inmuebles en paralelo.
final allMyPaymentsProvider = FutureProvider.autoDispose<List<(Payment, Committee)>>((ref) async {
  final committees = await ref.watch(myCommitteesProvider.future);
  final paymentRepo = ref.watch(paymentRepositoryProvider);
  final lists = await Future.wait(committees.map((c) => paymentRepo.byCommittee(c.id)));
  return [
    for (var i = 0; i < committees.length; i++)
      for (final p in lists[i])
        if (!p.isCancelled) (p, committees[i]),
  ];
});

/// TODOS los gastos de TODOS los inmuebles del administrador, cada uno con su
/// inmueble — alimenta el armador de reportes.
final allMyExpensesProvider = FutureProvider.autoDispose<List<(Expense, Committee)>>((ref) async {
  final committees = await ref.watch(myCommitteesProvider.future);
  final expenseRepo = ref.watch(expenseRepositoryProvider);
  final lists = await Future.wait(committees.map((c) => expenseRepo.byCommittee(c.id)));
  return [
    for (var i = 0; i < committees.length; i++)
      for (final e in lists[i]) (e, committees[i]),
  ];
});

/// Catálogo de formas de pago, editable por el Superadmin (migración 069).
/// Ordenado por `sortOrder`; incluye inactivas (la UI de registrar pago filtra
/// a `isActive` para nuevos registros, pero necesita las inactivas para
/// mostrar el label correcto de pagos históricos).
final paymentMethodsProvider = FutureProvider.autoDispose<List<CatalogEntry>>((ref) {
  return ref.watch(catalogRepositoryProvider).paymentMethods();
});

/// Catálogo de categorías de gasto, editable por el Superadmin.
final expenseCategoriesProvider = FutureProvider.autoDispose<List<CatalogEntry>>((ref) {
  return ref.watch(catalogRepositoryProvider).expenseCategories();
});

/// Catálogo de tipos de desperfecto sugeridos, editable por el Superadmin.
final failureTypesProvider = FutureProvider.autoDispose<List<FailureType>>((ref) {
  return ref.watch(failureTypeRepositoryProvider).all();
});

/// Todos los reportes de bug (solo Superadmin, el RLS lo garantiza).
final allBugReportsProvider = FutureProvider.autoDispose<List<BugReport>>((ref) {
  return ref.watch(bugReportRepositoryProvider).all();
});

/// Reportes de bug pendientes (badge del Superadmin en Estado).
final pendingBugReportsCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(allBugReportsProvider).maybeWhen(
        data: (reports) => reports.where((b) => !b.isAttended).length,
        orElse: () => 0,
      );
});

/// Resumen de recaudado/gastado del inmueble para el residente (transparencia
/// opcional, `committee.shareFinances`). La pantalla solo lo pide/muestra
/// cuando ese flag está activo; el backend además lo hace cumplir (RLS/RPC).
final financeSummaryProvider =
    FutureProvider.autoDispose.family<FinanceSummary, String>((ref, committeeId) {
  return ref.watch(committeeRepositoryProvider).financeSummary(committeeId);
});

/// Todos los comités (auditoría global del super usuario).
final allCommitteesProvider = FutureProvider.autoDispose<List<Committee>>((ref) async {
  return ref.watch(committeeRepositoryProvider).all();
});

/// Ocupación GLOBAL de habitaciones (panel del super usuario): (ocupadas,
/// totales) sumando todos los inmuebles; null si aún no hay habitaciones.
final globalOccupancyProvider = FutureProvider.autoDispose<(int, int)?>((ref) async {
  final committees = await ref.watch(allCommitteesProvider.future);
  final roomRepo = ref.watch(roomRepositoryProvider);
  final memberRepo = ref.watch(memberRepositoryProvider);
  final roomLists = await Future.wait(committees.map((c) => roomRepo.byCommittee(c.id)));
  final total = roomLists.fold<int>(0, (s, l) => s + l.length);
  if (total == 0) return null;
  final roomIds = {for (final l in roomLists) for (final r in l) r.id};
  final memberLists = await Future.wait(committees.map((c) => memberRepo.byCommittee(c.id)));
  final occupied = <String>{
    for (final l in memberLists)
      for (final m in l)
        if (m.roomId != null && roomIds.contains(m.roomId)) m.roomId!,
  };
  return (occupied.length, total);
});

/// Todos los pagos (auditoría global del super usuario).
final allPaymentsProvider = FutureProvider.autoDispose<List<Payment>>((ref) async {
  return ref.watch(paymentRepositoryProvider).all();
});

/// Todas las cuentas (administración de perfiles del super usuario).
final allUsersProvider = FutureProvider.autoDispose<List<AppUser>>((ref) async {
  return ref.watch(authRepositoryProvider).listAllUsers();
});

/// Número de residentes por inmueble (super usuario). Para el listado de admins.
final memberCountsProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  return ref.watch(memberRepositoryProvider).memberCountsByCommittee();
});

/// Número de auxiliares (`committee_roles.role='vocal'`) por inmueble (super
/// usuario). Mismo patrón que [memberCountsProvider], para el desglose por rol.
final staffCountsProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  return ref.watch(authRepositoryProvider).staffCountsByCommittee();
});

/// TODOS los residentes de TODOS los inmuebles del sistema (super usuario),
/// cada uno con su inmueble — para el directorio global "Residentes" de
/// Global. Mismo patrón fan-out que [allMyMembersProvider], partiendo de
/// [allCommitteesProvider] (todos los comités, no solo los del admin).
final allMembersGlobalProvider =
    FutureProvider.autoDispose<List<(Member, Committee, String?)>>((ref) async {
  final committees = await ref.watch(allCommitteesProvider.future);
  final memberRepo = ref.watch(memberRepositoryProvider);
  final roomRepo = ref.watch(roomRepositoryProvider);
  final lists = await Future.wait(committees.map((c) => memberRepo.byCommittee(c.id)));
  final roomLists = await Future.wait(committees.map((c) => roomRepo.byCommittee(c.id)));
  final roomNames = {
    for (final rooms in roomLists)
      for (final r in rooms) r.id: r.name,
  };
  return [
    for (var i = 0; i < committees.length; i++)
      for (final m in lists[i]) (m, committees[i], roomNames[m.roomId]),
  ];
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
