import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_notification.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Notificaciones del usuario (para el tesorero: acuses de recibo de los
/// vecinos, entre otras). Tocar una la marca como leída.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifsAsync = ref.watch(myNotificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notificaciones')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myNotificationsProvider),
        child: notifsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
          data: (notifs) => notifs.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 160),
                  Center(child: Text('Sin notificaciones.', style: TextStyle(color: Colors.grey[600]))),
                ])
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: notifs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _NotificationTile(notifs[i]),
                ),
        ),
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile(this.n);
  final AppNotification n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      color: n.isRead ? null : AppTheme.primarySoft,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.white,
          child: Icon(_iconFor(n), color: AppTheme.primary),
        ),
        title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: n.description != null ? Text(n.description!) : null,
        trailing: n.isRead ? null : const Icon(Icons.circle, size: 10, color: AppTheme.primary),
        onTap: () async {
          if (!n.isRead) {
            await ref.read(notificationRepositoryProvider).markRead(n.id);
            ref.invalidate(myNotificationsProvider);
          }
        },
      ),
    );
  }

  IconData _iconFor(AppNotification n) => switch (n.type) {
        NotificationType.receiptAcknowledged => Icons.done_all,
        NotificationType.paymentReceived => Icons.payments_outlined,
        NotificationType.paymentCancelled => Icons.money_off,
        NotificationType.tariffChanged => Icons.attach_money,
        NotificationType.newAnnouncement => Icons.campaign_outlined,
        NotificationType.announcementRead => Icons.mark_email_read_outlined,
        NotificationType.paymentPending => Icons.schedule,
        NotificationType.anomalyReported => Icons.report_problem_outlined,
        NotificationType.anomalyAttended => Icons.check_circle_outline,
        NotificationType.ineSubmitted => Icons.badge_outlined,
        NotificationType.ineApproved => Icons.verified_outlined,
        NotificationType.ineRejected => Icons.gpp_bad_outlined,
        NotificationType.committeePending => Icons.pending_actions_outlined,
        NotificationType.committeeVerified => Icons.verified_user_outlined,
        NotificationType.joinRequested => Icons.person_add_alt_outlined,
        NotificationType.joinApproved => Icons.how_to_reg_outlined,
        NotificationType.joinRejected => Icons.person_off_outlined,
        NotificationType.meetingCalled => Icons.groups,
      };
}
