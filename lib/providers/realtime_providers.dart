import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_config.dart';
import 'data_providers.dart';
import 'session_providers.dart';

/// Escucha en vivo (Supabase Realtime) los cambios que deben reflejarse al
/// instante mientras la app está ABIERTA, sin necesidad de salir y volver a
/// entrar. NO requiere Firebase: usa el websocket que ya trae Supabase.
///
/// El push con la app CERRADA es otra cosa (FCM); ver [docs/PUSH_FCM.md].
///
/// Se mantiene vivo mientras un *shell* lo observe (`ref.watch`). Al cambiar de
/// comité o cerrar sesión se desuscribe y vuelve a suscribirse solo.
///
/// En modo mock (sin Supabase) es un no-op: no hay servidor que escuchar.
final realtimeWatcherProvider = Provider.autoDispose<void>((ref) {
  if (!AppConfig.useSupabase) return;

  final user = ref.watch(sessionProvider);
  if (user == null) return;
  final committeeId = ref.watch(activeCommitteeIdProvider);

  final client = Supabase.instance.client;
  final channel = client.channel('el-agua-live-${user.id}');

  // Notificaciones propias (campana): acuses, tarifas, anomalías, avisos.
  channel.onPostgresChanges(
    event: PostgresChangeEvent.all,
    schema: 'public',
    table: 'notifications',
    filter: PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'user_id',
      value: user.id,
    ),
    callback: (_) => ref.invalidate(myNotificationsProvider),
  );

  if (committeeId != null) {
    // Anomalías del comité (badge rojo del tesorero/vocal). Este era el bug:
    // antes solo se refrescaba al reiniciar la app.
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'anomaly_reports',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'committee_id',
        value: committeeId,
      ),
      callback: (_) => ref.invalidate(committeeAnomaliesProvider),
    );

    // Avisos nuevos del comité.
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'announcements',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'committee_id',
        value: committeeId,
      ),
      callback: (_) => ref.invalidate(announcementsProvider),
    );

    // Pagos del comité (resumen del inicio y clasificación al corriente/deben).
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'payments',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'committee_id',
        value: committeeId,
      ),
      callback: (_) {
        ref.invalidate(committeePaymentsProvider);
        ref.invalidate(membersProvider);
      },
    );

    // Solicitudes para unirse (badge en vivo del tesorero/vocal).
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'committee_join_requests',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'committee_id',
        value: committeeId,
      ),
      callback: (_) => ref.invalidate(pendingJoinRequestsProvider),
    );

    // Reuniones del comité (lista en vivo para staff y vecinos).
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'meetings',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'committee_id',
        value: committeeId,
      ),
      callback: (_) => ref.invalidate(committeeMeetingsProvider),
    );
  }

  channel.subscribe();
  ref.onDispose(() => client.removeChannel(channel));
});
