import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/committee_vocab.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/verification.dart';
import '../../models/announcement.dart';
import '../../models/enums.dart';
import '../../models/meeting.dart';
import '../../models/member.dart';
import '../../models/receipt.dart';
import '../../models/room.dart';
import '../../providers/data_providers.dart';
import '../../providers/realtime_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import '../admin/announcements_screen.dart';
import '../admin/member_contract_screen.dart';
import '../admin/notifications_screen.dart';
import '../common/read_only_banner.dart';
import '../common/role_profile_screen.dart';
import 'committee_profile_screen.dart';
import 'report_anomaly_screen.dart';

/// Pestaña activa del vecino. Externamente (al tocar una notificación) se puede
/// llevar al vecino a "Mis pagos" (1) o "Avisos" (2).
final memberShellTabProvider = StateProvider<int>((ref) => 0);

/// Contenedor del Vecino: su estado, sus recibos (con acuse), avisos y perfil.
class MemberShell extends ConsumerWidget {
  const MemberShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(realtimeWatcherProvider); // escucha en vivo (Realtime)
    final index = ref.watch(memberShellTabProvider);
    final frozen = ref.watch(activeCommitteeProvider).valueOrNull?.frozen ?? false;
    final bodies = <Widget>[
      const _MemberHome(),
      const _MyPaymentsTab(),
      const AnnouncementsScreen(canCreate: false),
      Scaffold(appBar: AppBar(title: const Text('Mi perfil')), body: const RoleProfileScreen()),
    ];

    return Scaffold(
      body: Column(
        children: [
          if (frozen)
            const ReadOnlyBanner(
              message: 'Tu inmueble está en solo lectura por ahora. Puedes consultar tu información.',
            ),
          Expanded(child: IndexedStack(index: index, children: bodies)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => ref.read(memberShellTabProvider.notifier).state = i,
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
          if (member != null) ...[
            _RentaCard(member: member, vocab: CommitteeVocab.forKind(committee?.propertyKind ?? PropertyKind.rental)),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.description_outlined, color: AppTheme.primary),
                title: const Text('Mi contrato'),
                subtitle: const Text('Ver las fotos de tu contrato firmado'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => MemberContractScreen(member: member, readOnly: true)),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (committee != null) ...[
            if (!committee.isVerified) const UnverifiedBanner(text: kUnverifiedCommitteeText),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.primarySoft,
                  child: Icon(Icons.apartment, color: AppTheme.primary),
                ),
                title: Text(committee.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(committee.isVerified
                    ? 'Inmueble verificado · ver responsables'
                    : 'Inmueble sin verificar · ver responsables'),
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
            if (committee.shareFinances) ...[
              _FinanceSummaryCard(committeeId: committee.id, vocab: CommitteeVocab.forKind(committee.propertyKind)),
              const SizedBox(height: 8),
            ],
          ],
          // Cambiar de inmueble (por si el residente tuviera cuenta en varios).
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
                  labelText: 'Inmueble activo',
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
          if (member != null)
            OutlinedButton.icon(
              // Congelado (admin inhabilitado): solo lectura, sin nuevos reportes.
              onPressed: (committee?.frozen ?? false)
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => ReportAnomalyScreen(member: member)),
                      ),
              icon: const Icon(Icons.report_problem_outlined, color: AppTheme.danger),
              label: const Text('Reportar desperfecto'),
            ),
          // 1) Avisos del inmueble (importantes fijados arriba, con badge).
          const SizedBox(height: 20),
          Text('Avisos del inmueble', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (avisos.isEmpty)
            Text('Sin avisos.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
          else
            for (final a in announcementsForDisplay(avisos))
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
                  final sorted = meetingsForDisplay(meetings);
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
                      ? Text('Aún no has reportado desperfectos.',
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

/// Tarjeta "Mi renta": monto, periodicidad y próximo vencimiento del residente.
/// Ver CLAUDE.md > Residente.
class _RentaCard extends ConsumerWidget {
  const _RentaCard({required this.member, required this.vocab});
  final Member member;
  final CommitteeVocab vocab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final rooms = ref.watch(roomsProvider).valueOrNull ?? const <Room>[];
    final room = rooms.where((r) => r.id == member.roomId).firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.home_outlined, color: AppTheme.primary),
                const SizedBox(width: 8),
                Text('Mi ${vocab.feeLower}', style: theme.textTheme.titleMedium),
              ],
            ),
            if (room != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.meeting_room_outlined, size: 18, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text('Habitación: ${room.name}',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w500)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (member.hasBilling) ...[
              Text(
                '\$${member.billingAmount!.toStringAsFixed(0)} · ${member.billingFrequency!.label}',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (member.nextDueDate != null) ...[
                const SizedBox(height: 4),
                Text('Próximo pago: ${formatDate(member.nextDueDate)}'),
              ],
              if (member.billingEndDate != null)
                Text('Contrato hasta: ${formatDate(member.billingEndDate)}',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            ] else
              Text('Tu administrador aún no registra tu ${vocab.feeLower}.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// Resumen de transparencia (recaudado/gastado del inmueble): solo aparece
/// cuando el administrador activó "Compartir resumen de gastos con los
/// vecinos". Nunca muestra pagos individuales de otros residentes, solo el
/// agregado y la lista de gastos. Ver CLAUDE.md > Transparencia financiera.
class _FinanceSummaryCard extends ConsumerWidget {
  const _FinanceSummaryCard({required this.committeeId, required this.vocab});
  final String committeeId;
  final CommitteeVocab vocab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summaryAsync = ref.watch(financeSummaryProvider(committeeId));
    final categoryLabels = {
      for (final c in ref.watch(expenseCategoriesProvider).valueOrNull ?? const []) c.code: c.label,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.pie_chart_outline, color: AppTheme.primary),
                const SizedBox(width: 8),
                Text('Cómo se usa la ${vocab.feeLower}', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            summaryAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator())),
              error: (_, _) => Text('No se pudo cargar el resumen.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              data: (summary) {
                if (summary.expenses.isEmpty && summary.recaudado == 0) {
                  return Text('Aún no hay movimientos que mostrar.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant));
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Recaudado',
                                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
                              Text('\$${summary.recaudado.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.w700, color: Colors.green)),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Gastado',
                                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
                              Text('\$${summary.gastado.toStringAsFixed(0)}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (summary.expenses.isNotEmpty) ...[
                      const Divider(height: 24),
                      Text('Gastos recientes', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 4),
                      for (final e in summary.expenses.take(5))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '${categoryLabels[e.category] ?? e.category}: ${e.description} · \$${e.amount.toStringAsFixed(0)} · '
                            '${formatDate(e.expenseDate)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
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
                  Text('Residente: ${member.name}'),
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
                    const SnackBar(content: Text('¡Gracias! Se notificó a tu administrador.')),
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
