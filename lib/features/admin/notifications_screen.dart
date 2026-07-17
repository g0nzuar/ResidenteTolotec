import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/announcement.dart';
import '../../models/app_notification.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import '../auth/ine_upload_screen.dart';
import '../member/committee_profile_screen.dart';
import '../member/member_shell.dart';
import 'announcements_screen.dart';
import 'anomalies_screen.dart';
import 'join_requests_screen.dart';
import 'meetings_screen.dart';
import 'members_screen.dart';

/// Lleva al usuario a la pantalla/elemento que corresponde a la notificación.
void openNotificationTarget(BuildContext context, WidgetRef ref, AppNotification n) {
  final user = ref.read(sessionProvider);
  final isStaff = user?.isStaff ?? false;
  final data = n.data ?? const {};
  String? sid(String k) => data[k] is String ? data[k] as String : null;

  void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  Widget wrap(String title, Widget child) =>
      Scaffold(appBar: AppBar(title: Text(title)), body: child);
  void memberTab(int i) {
    ref.read(memberShellTabProvider.notifier).state = i;
    Navigator.of(context).maybePop(); // vuelve al shell, que muestra esa pestaña
  }

  Announcement? findAnnouncement(String? id) {
    if (id == null) return null;
    for (final a in ref.read(announcementsProvider).valueOrNull ?? const <Announcement>[]) {
      if (a.id == id) return a;
    }
    return null;
  }

  switch (n.type) {
    case NotificationType.newAnnouncement:
    case NotificationType.announcementRead:
      final ann = findAnnouncement(sid('announcement_id'));
      if (isStaff && ann != null) {
        push(AnnouncementReadsScreen(announcement: ann));
      } else if (isStaff) {
        push(const AnnouncementsScreen());
      } else {
        memberTab(2); // Avisos
      }
      return;
    case NotificationType.tariffChanged:
      // Cambio de cuota (ahora por residente): el staff va a la lista de
      // residentes; el residente a su inicio (muestra "Mi renta").
      if (isStaff) {
        push(wrap('Residentes', const MembersScreen()));
      } else {
        memberTab(0);
      }
      return;
    case NotificationType.paymentReceived:
    case NotificationType.paymentCancelled:
    case NotificationType.paymentPending:
    case NotificationType.receiptAcknowledged:
      if (isStaff) {
        push(wrap('Residentes', const MembersScreen()));
      } else {
        memberTab(1); // Mis pagos
      }
      return;
    case NotificationType.paymentDueSoon:
    case NotificationType.paymentDueToday:
      // Vencimiento de renta: el staff ve a sus residentes; el residente, su inicio
      // (que muestra su renta y próximo pago).
      if (isStaff) {
        push(wrap('Residentes', const MembersScreen()));
      } else {
        memberTab(0);
      }
      return;
    case NotificationType.joinRequested:
      push(const JoinRequestsScreen());
      return;
    case NotificationType.joinApproved:
    case NotificationType.joinRejected:
    case NotificationType.committeeVerified:
      push(const CommitteeProfileScreen());
      return;
    case NotificationType.anomalyReported:
      if (isStaff) push(const AnomaliesScreen());
      return;
    case NotificationType.anomalyAttended:
      if (!isStaff) memberTab(0); // el inicio muestra "Mis reportes"
      return;
    case NotificationType.ineApproved:
    case NotificationType.ineRejected:
      push(const IneUploadScreen());
      return;
    case NotificationType.meetingCalled:
      if (isStaff) {
        push(const MeetingsScreen());
      } else {
        memberTab(0); // el inicio muestra "Reuniones"
      }
      return;
    case NotificationType.committeePending:
    case NotificationType.ineSubmitted:
    case NotificationType.bugReported:
      return; // notificaciones del super: sin destino directo
  }
}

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
          if (context.mounted) openNotificationTarget(context, ref, n);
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
        NotificationType.paymentDueSoon => Icons.event_outlined,
        NotificationType.paymentDueToday => Icons.notification_important_outlined,
        NotificationType.bugReported => Icons.bug_report_outlined,
      };
}
