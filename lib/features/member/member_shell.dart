import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/verification.dart';
import '../../models/member.dart';
import '../../models/receipt.dart';
import '../../providers/data_providers.dart';
import '../../providers/realtime_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import '../admin/announcements_screen.dart';
import '../admin/notifications_screen.dart';
import '../common/role_profile_screen.dart';
import 'committee_discovery_screen.dart';
import 'committee_profile_screen.dart';
import 'report_anomaly_screen.dart';

/// Contenedor del Vecino: su estado, sus recibos (con acuse), avisos y perfil.
class MemberShell extends ConsumerStatefulWidget {
  const MemberShell({super.key});

  @override
  ConsumerState<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends ConsumerState<MemberShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    ref.watch(realtimeWatcherProvider); // escucha en vivo (Realtime)
    final bodies = <Widget>[
      const _MemberHome(),
      const _MyPaymentsTab(),
      const AnnouncementsScreen(canCreate: false),
      Scaffold(appBar: AppBar(title: const Text('Mi perfil')), body: const RoleProfileScreen()),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: bodies),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Mis pagos'),
          NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign), label: 'Avisos'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}

class _MemberHome extends ConsumerWidget {
  const _MemberHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final member = ref.watch(previewMemberProvider).valueOrNull;
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    final avisos = ref.watch(announcementsProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi cuenta'),
        actions: const [_MemberNotificationsButton()],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(membersProvider);
          ref.invalidate(activeCommitteeProvider);
          ref.invalidate(announcementsProvider);
          ref.invalidate(committeeAnomaliesProvider);
          ref.invalidate(committeeMeetingsProvider);
          ref.invalidate(myMemberCommitteesProvider);
          ref.invalidate(myNotificationsProvider);
        },
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Builder(builder: (context) {
            final dark = theme.brightness == Brightness.dark;
            final delinquent = member != null && member.isDelinquent;
            // Verdes/rojos pastel que se leen bien en oscuro y en claro.
            final bg = delinquent
                ? (dark ? const Color(0xFF3A2326) : Colors.red.shade50)
                : (dark ? const Color(0xFF1E3A30) : const Color(0xFFE9F8F0));
            final fg = delinquent
                ? (dark ? const Color(0xFFFFB4AB) : Colors.red.shade700)
                : (dark ? const Color(0xFF8DE6BC) : const Color(0xFF177A52));
            return Card(
              color: bg,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mi estado', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      member?.debtLabel ?? 'Sin información',
                      style: theme.textTheme.headlineSmall?.copyWith(color: fg, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          if (committee != null) ...[
            if (!committee.isVerified) const UnverifiedBanner(text: kUnverifiedCommitteeText),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.primarySoft,
                  child: Icon(Icons.water_drop_outlined, color: AppTheme.primary),
                ),
                title: Text(committee.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(committee.isVerified
                    ? 'Comité verificado · ver responsables'
                    : 'Comité sin verificar · ver responsables'),
                trailing: Icon(
                  committee.isVerified ? Icons.verified : Icons.chevron_right,
                  color: committee.isVerified ? Colors.green.shade600 : null,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CommitteeProfileScreen()),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          // Cambiar de comité (un vecino puede tener propiedades en varios).
          Builder(builder: (context) {
            final mine = ref.watch(myMemberCommitteesProvider).valueOrNull ?? const [];
            if (mine.length < 2) return const SizedBox.shrink();
            final activeId = ref.watch(activeCommitteeIdProvider);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DropdownButtonFormField<String>(
                initialValue: mine.any((c) => c.id == activeId) ? activeId : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Comité activo',
                  prefixIcon: Icon(Icons.swap_horiz),
                  border: OutlineInputBorder(),
                ),
                items: [for (final c in mine) DropdownMenuItem(value: c.id, child: Text(c.name))],
                onChanged: (v) async {
                  if (v == null) return;
                  await ref.read(sessionProvider.notifier).setActiveCommittee(v);
                  ref.invalidate(membersProvider);
                  ref.invalidate(activeCommitteeProvider);
                  ref.invalidate(announcementsProvider);
                },
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CommitteeDiscoveryScreen()),
            ),
            icon: const Icon(Icons.travel_explore_outlined, color: AppTheme.primary),
            label: const Text('Buscar y seguir comités'),
          ),
          const SizedBox(height: 12),
          if (member != null)
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ReportAnomalyScreen(member: member)),
              ),
              icon: const Icon(Icons.report_problem_outlined, color: AppTheme.danger),
              label: const Text('Reportar anomalía'),
            ),
          // 1) Avisos del comité (importantes fijados arriba, con badge).
          const SizedBox(height: 20),
          Text('Avisos del comité', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (avisos.isEmpty)
            Text('Sin avisos.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
          else
            for (final a in ([...avisos]..sort((x, y) {
              if (x.isImportant != y.isImportant) return x.isImportant ? -1 : 1;
              return (y.createdAt ?? DateTime(0)).compareTo(x.createdAt ?? DateTime(0));
            })))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  isThreeLine: true,
                  leading: Icon(Icons.campaign_outlined, color: a.isImportant ? Colors.red.shade600 : null),
                  title: Row(
                    children: [
                      Expanded(child: Text(a.title)),
                      if (a.isImportant)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: Colors.red.shade600, borderRadius: BorderRadius.circular(20)),
                          child: const Text('Importante',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.content, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (a.expiresAt != null)
                        Text('Vigente hasta el ${formatDate(a.expiresAt)}',
                            style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontWeight: FontWeight.w600)),
                      if (a.createdAt != null)
                        Text('Publicado el ${formatDateTime(a.createdAt)}',
                            style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    ],
                  ),
                ),
              ),
          // 2) Reuniones del comité (más reciente a más antigua).
          const SizedBox(height: 20),
          Text('Reuniones', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          ref.watch(committeeMeetingsProvider).when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(8),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Text('No se pudieron cargar las reuniones.',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                data: (meetings) {
                  if (meetings.isEmpty) {
                    return Text('Sin reuniones convocadas.',
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant));
                  }
                  final sorted = [...meetings]..sort((x, y) => y.scheduledAt.compareTo(x.scheduledAt));
                  return Column(
                    children: [
                      for (final m in sorted)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            isThreeLine: true,
                            leading: Icon(m.isActive ? Icons.event : Icons.event_available,
                                color: m.isActive ? AppTheme.primary : Colors.grey),
                            title: Text(m.reason),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.place),
                                Text(formatDateTime(m.scheduledAt),
                                    style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                              ],
                            ),
                            trailing: Text(m.isActive ? 'Próxima' : 'Realizada',
                                style: TextStyle(
                                    color: m.isActive ? AppTheme.primary : Colors.grey,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                    ],
                  );
                },
              ),
          // 3) Mis reportes (al final).
          if (member != null) ...[
            const SizedBox(height: 20),
            Text('Mis reportes', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ref.watch(myReportedAnomaliesProvider).when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(8),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Text('No se pudieron cargar tus reportes.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  data: (reportes) => reportes.isEmpty
                      ? Text('Aún no has reportado anomalías.',
                          style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
                      : Column(
                          children: [
                            for (final a in reportes)
                              Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  isThreeLine: true,
                                  leading: Icon(
                                    a.isAttended ? Icons.check_circle : Icons.hourglass_top,
                                    color: a.isAttended ? Colors.green.shade600 : Colors.orange.shade700,
                                  ),
                                  title: Text(a.failureType),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(a.address),
                                      if (a.createdAt != null)
                                        Text('Reportada el ${formatDateTime(a.createdAt)}',
                                            style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                                      if (a.isAttended && a.attendedAt != null)
                                        Text('Atendida el ${formatDateTime(a.attendedAt)}',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.green.shade700,
                                                fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                  trailing: Text(
                                    a.isAttended ? 'Atendida' : 'Pendiente',
                                    style: TextStyle(
                                      color: a.isAttended ? Colors.green.shade700 : Colors.orange.shade800,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
          ],
        ],
      ),
      ),
    );
  }
}

/// Campana de notificaciones del vecino (acuses, avisos, tarifa) con badge.
class _MemberNotificationsButton extends ConsumerWidget {
  const _MemberNotificationsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(myNotificationsProvider).maybeWhen(
          data: (n) => n.where((e) => !e.isRead).length,
          orElse: () => 0,
        );
    return IconButton(
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      ),
    );
  }
}

class _MyPaymentsTab extends ConsumerWidget {
  const _MyPaymentsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(previewMemberProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Mis pagos')),
      body: member == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(memberReceiptsProvider(member.id)),
              child: ref.watch(memberReceiptsProvider(member.id)).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (receipts) => receipts.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 160),
                        Center(child: Text('Aún no tienes recibos.', style: TextStyle(color: Colors.grey[600]))),
                      ])
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: receipts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _ReceiptTile(receipt: receipts[i], member: member),
                      ),
              ),
            ),
    );
  }
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({required this.receipt, required this.member});
  final Receipt receipt;
  final Member member;

  @override
  Widget build(BuildContext context) {
    final acked = receipt.isAcknowledged;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: acked ? Colors.green.shade50 : AppTheme.primarySoft,
          child: Icon(acked ? Icons.done_all : Icons.receipt_long,
              color: acked ? Colors.green.shade700 : AppTheme.primary),
        ),
        title: Text(receipt.description ?? 'Recibo de pago',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        isThreeLine: receipt.issuedByLabel != null,
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              acked ? 'Acuse de recibido enviado' : 'Pendiente: toca para dar acuse',
              style: TextStyle(
                color: acked ? Colors.green.shade700 : Colors.orange.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (receipt.issuedByLabel != null)
              Text('Expedido por: ${receipt.issuedByLabel}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          ],
        ),
        trailing: acked
            ? Icon(Icons.check_circle, color: Colors.green.shade600)
            : const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => MemberReceiptScreen(receipt: receipt, member: member)),
        ),
      ),
    );
  }
}

/// Detalle del recibo para el vecino, con botón ACUSE RECIBIDO (flujo 5).
class MemberReceiptScreen extends ConsumerWidget {
  const MemberReceiptScreen({super.key, required this.receipt, required this.member});
  final Receipt receipt;
  final Member member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Recibo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(receipt.description ?? 'Recibo de pago', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  if (receipt.details != null) Text(receipt.details!),
                  const Divider(height: 24),
                  if (receipt.issuedByLabel != null) ...[
                    Text('Expedido por: ${receipt.issuedByLabel}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                  ],
                  Text('Vecino: ${member.name}'),
                  const SizedBox(height: 4),
                  Text('Recibido el ${formatDateTime(receipt.sentAt ?? receipt.generatedAt)}',
                      style: TextStyle(color: Colors.grey[700])),
                  const SizedBox(height: 12),
                  if (receipt.isAcknowledged)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Diste tu acuse el ${formatDateTime(receipt.acknowledgedAt)}',
                            style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (!receipt.isAcknowledged)
            FilledButton.icon(
              onPressed: () async {
                final user = ref.read(sessionProvider)!;
                await ref.read(receiptRepositoryProvider)
                    .acknowledge(receiptId: receipt.id, byUserId: user.id);
                ref.invalidate(memberReceiptsProvider(member.id));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('¡Gracias! Se notificó al tesorero.')),
                  );
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.done_all),
              label: const Text('Acuse recibido'),
            ),
        ],
      ),
    );
  }
}
