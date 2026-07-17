import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_config.dart';
import '../data/local/local_store.dart';
import '../data/mock/in_memory_repositories.dart';
import '../data/offline/offline_repositories.dart';
import '../data/repositories/repositories.dart';
import '../data/supabase/supabase_auth_repository.dart';
import '../data/supabase/supabase_data_repositories.dart';

/// Punto único de inyección de dependencias de la capa de datos.
///
/// - Mock: implementaciones en memoria (sin red).
/// - Supabase: repos reales envueltos por decoradores **offline-first**
///   (lectura con caché + escritura con cola de sync). Ver
///   [data/offline/offline_repositories.dart].
///
/// La app depende solo de las interfaces; cambiar de capa no toca UI ni lógica.

/// Infra offline (caché Hive + cola + conectividad). La inicializa `main()` y la
/// inyecta por override cuando `AppConfig.useSupabase` es true; en mock es null.
final offlineInfraProvider = Provider<OfflineInfra?>((ref) => null);

/// Si la app usa Supabase. Por defecto = [AppConfig.useSupabase] (producción).
/// Las pruebas lo sobreescriben a `false` para usar repos en memoria sin red.
final useSupabaseProvider = Provider<bool>((ref) => AppConfig.useSupabase);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return ref.watch(useSupabaseProvider)
      ? SupabaseAuthRepository(Supabase.instance.client)
      : InMemoryAuthRepository();
});

/// Contratos (imágenes) de los residentes. No pasa por la capa offline: la
/// subida/lectura necesita Storage y red (como avatares/INE).
final contractRepositoryProvider = Provider<ContractRepository>((ref) {
  return ref.watch(useSupabaseProvider)
      ? SupabaseContractRepository(Supabase.instance.client)
      : InMemoryContractRepository();
});

/// Catálogo de habitaciones por inmueble. Config pequeña que no requiere caché
/// offline (como contratos/avatares): va directo a la implementación activa.
final roomRepositoryProvider = Provider<RoomRepository>((ref) {
  return ref.watch(useSupabaseProvider)
      ? SupabaseRoomRepository(Supabase.instance.client)
      : InMemoryRoomRepository();
});

/// Catálogo global de tipos de desperfecto sugeridos. Igual que `rooms`: config
/// pequeña, no requiere caché offline.
final failureTypeRepositoryProvider = Provider<FailureTypeRepository>((ref) {
  return ref.watch(useSupabaseProvider)
      ? SupabaseFailureTypeRepository(Supabase.instance.client)
      : InMemoryFailureTypeRepository();
});

/// Reportes de bug (cualquier rol -> Superadmin). No pasa por la capa offline:
/// la subida de captura necesita Storage y red (como contratos/avatares/INE).
final bugReportRepositoryProvider = Provider<BugReportRepository>((ref) {
  return ref.watch(useSupabaseProvider)
      ? SupabaseBugReportRepository(Supabase.instance.client)
      : InMemoryBugReportRepository();
});

/// Conjunto cohesivo de repos de datos (comparten infra/sync). Cada provider
/// público de abajo expone uno de ellos.
class _DataRepos {
  _DataRepos({
    required this.committee,
    required this.member,
    required this.payment,
    required this.receipt,
    required this.expense,
    required this.announcement,
    required this.notification,
    required this.anomaly,
    required this.catalog,
    required this.sync,
  });

  final CommitteeRepository committee;
  final MemberRepository member;
  final PaymentRepository payment;
  final ReceiptRepository receipt;
  final ExpenseRepository expense;
  final AnnouncementRepository announcement;
  final NotificationRepository notification;
  final AnomalyRepository anomaly;
  final CatalogRepository catalog;
  final SyncRunner? sync;
}

final _dataReposProvider = Provider<_DataRepos>((ref) {
  if (!ref.watch(useSupabaseProvider)) {
    return _DataRepos(
      committee: InMemoryCommitteeRepository(),
      member: InMemoryMemberRepository(),
      payment: InMemoryPaymentRepository(),
      receipt: InMemoryReceiptRepository(),
      expense: InMemoryExpenseRepository(),
      announcement: InMemoryAnnouncementRepository(),
      notification: InMemoryNotificationRepository(),
      anomaly: InMemoryAnomalyRepository(),
      catalog: InMemoryCatalogRepository(),
      sync: null,
    );
  }

  final db = Supabase.instance.client;
  final onlineCommittee = SupabaseCommitteeRepository(db);
  final onlineMember = SupabaseMemberRepository(db);
  final onlinePayment = SupabasePaymentRepository(db);
  final onlineReceipt = SupabaseReceiptRepository(db);
  final onlineExpense = SupabaseExpenseRepository(db);
  final onlineAnnouncement = SupabaseAnnouncementRepository(db);
  final onlineNotification = SupabaseNotificationRepository(db);
  final onlineAnomaly = SupabaseAnomalyRepository(db);
  final onlineCatalog = SupabaseCatalogRepository(db);

  final infra = ref.watch(offlineInfraProvider);
  if (infra == null) {
    // Supabase sin infra offline (no debería ocurrir si main inicializó Hive):
    // se usa el camino online directo, sin caché.
    return _DataRepos(
      committee: onlineCommittee,
      member: onlineMember,
      payment: onlinePayment,
      receipt: onlineReceipt,
      expense: onlineExpense,
      announcement: onlineAnnouncement,
      notification: onlineNotification,
      anomaly: onlineAnomaly,
      catalog: onlineCatalog,
      sync: null,
    );
  }

  final sync = SyncRunner(
    infra: infra,
    committee: onlineCommittee,
    member: onlineMember,
    payment: onlinePayment,
    receipt: onlineReceipt,
    expense: onlineExpense,
    announcement: onlineAnnouncement,
    notification: onlineNotification,
    anomaly: onlineAnomaly,
  );

  // Sincroniza al recuperar señal y una vez al construir.
  final sub = infra.connectivity.onChange.listen((online) {
    if (online) sync.flush();
  });
  ref.onDispose(sub.cancel);
  unawaited(sync.flush());

  return _DataRepos(
    committee: OfflineCommitteeRepository(onlineCommittee, infra, sync),
    member: OfflineMemberRepository(onlineMember, infra, sync),
    payment: OfflinePaymentRepository(onlinePayment, infra, sync),
    receipt: OfflineReceiptRepository(onlineReceipt, infra, sync),
    expense: OfflineExpenseRepository(onlineExpense, infra, sync),
    announcement: OfflineAnnouncementRepository(onlineAnnouncement, infra, sync),
    notification: OfflineNotificationRepository(onlineNotification, infra, sync),
    anomaly: OfflineAnomalyRepository(onlineAnomaly, infra, sync),
    catalog: OfflineCatalogRepository(onlineCatalog, infra, sync),
    sync: sync,
  );
});

final committeeRepositoryProvider = Provider<CommitteeRepository>((ref) => ref.watch(_dataReposProvider).committee);
final memberRepositoryProvider = Provider<MemberRepository>((ref) => ref.watch(_dataReposProvider).member);
final paymentRepositoryProvider = Provider<PaymentRepository>((ref) => ref.watch(_dataReposProvider).payment);
final receiptRepositoryProvider = Provider<ReceiptRepository>((ref) => ref.watch(_dataReposProvider).receipt);
final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) => ref.watch(_dataReposProvider).expense);
final announcementRepositoryProvider =
    Provider<AnnouncementRepository>((ref) => ref.watch(_dataReposProvider).announcement);
final notificationRepositoryProvider =
    Provider<NotificationRepository>((ref) => ref.watch(_dataReposProvider).notification);
final anomalyRepositoryProvider =
    Provider<AnomalyRepository>((ref) => ref.watch(_dataReposProvider).anomaly);
final catalogRepositoryProvider =
    Provider<CatalogRepository>((ref) => ref.watch(_dataReposProvider).catalog);

/// Sincronizador de la cola offline (null en mock o sin infra). La UI puede
/// observar [SyncRunner.pendingCount] o llamar `flush()` manualmente.
final syncRunnerProvider = Provider<SyncRunner?>((ref) => ref.watch(_dataReposProvider).sync);
