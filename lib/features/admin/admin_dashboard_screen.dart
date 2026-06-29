import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/announcement.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import 'announcements_screen.dart';
import 'expenses_screen.dart';
import 'members_screen.dart';
import 'reports_screen.dart';

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
];

/// Inicio del tesorero (Stitch: "inicio_tesorero"): resumen del mes, accesos
/// rápidos y avisos recientes. Datos reales de los providers (hoy mock).
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final membersAsync = ref.watch(membersProvider);
    final paymentsAsync = ref.watch(committeePaymentsProvider);
    final announcementsAsync = ref.watch(announcementsProvider);
    final mesActual = _meses[DateTime.now().month - 1];

    final collected = paymentsAsync.maybeWhen(
      data: (p) => p.fold<double>(0, (s, e) => s + e.amount),
      orElse: () => 0.0,
    );
    final paymentsCount = paymentsAsync.maybeWhen(data: (p) => p.length, orElse: () => 0);
    final delinquents = membersAsync.maybeWhen(
      data: (m) => m.where((e) => e.isDelinquent).length,
      orElse: () => 0,
    );
    final upToDate = membersAsync.maybeWhen(
      data: (m) => m.where((e) => e.isUpToDate).length,
      orElse: () => 0,
    );
    final pendientesSync = ref.watch(syncRunnerProvider)?.pendingCount ?? 0;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(membersProvider);
        ref.invalidate(committeePaymentsProvider);
        ref.invalidate(announcementsProvider);
        ref.invalidate(committeeAnomaliesProvider);
        ref.invalidate(myNotificationsProvider);
        await Future.wait([
          ref.read(membersProvider.future),
          ref.read(committeePaymentsProvider.future),
          ref.read(announcementsProvider.future),
        ]);
      },
      child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (pendientesSync > 0) ...[
          Card(
            color: Colors.amber.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.amber.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.cloud_upload_outlined, color: Colors.amber.shade800),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$pendientesSync ${pendientesSync == 1 ? 'cambio guardado sin internet' : 'cambios guardados sin internet'}. '
                      'Se enviarán solos cuando haya señal.',
                      style: TextStyle(color: Colors.amber.shade900),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text('Resumen de ${mesActual[0].toUpperCase()}${mesActual.substring(1)}',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text('Estado del comité', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),

        // Tarjeta grande: cobrado este mes.
        Card(
          color: AppTheme.primary,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Cobrado este mes',
                        style: theme.textTheme.titleMedium?.copyWith(color: Colors.white70)),
                    const Icon(Icons.account_balance_wallet_outlined, color: Colors.white54),
                  ],
                ),
                const SizedBox(height: 8),
                Text('\$${collected.toStringAsFixed(0)}',
                    style: theme.textTheme.displaySmall?.copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                Text('$paymentsCount ${paymentsCount == 1 ? 'pago registrado' : 'pagos registrados'}',
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Dos tarjetas: al corriente / deben.
        Row(
          children: [
            Expanded(
              child: _MiniCard(
                label: 'Al corriente',
                value: '$upToDate',
                hint: 'vecinos',
                color: Colors.green.shade700,
                bg: Colors.green.shade50,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniCard(
                label: 'Deben',
                value: '$delinquents',
                hint: 'vecinos',
                color: Colors.red.shade700,
                bg: Colors.red.shade50,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        Text('Acciones rápidas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _openMembers(context),
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Registrar pago'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _openMembers(context),
                icon: const Icon(Icons.search),
                label: const Text('Quién debe'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _push(context, const ReportsScreen(), 'Reportes'),
                icon: const Icon(Icons.bar_chart),
                label: const Text('Reportes'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AnnouncementsScreen()),
                ),
                icon: const Icon(Icons.campaign_outlined),
                label: const Text('Avisos'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ExpensesScreen()),
                ),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Gastos'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        Text('Avisos recientes', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        announcementsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('No se pudieron cargar los avisos: $e'),
          data: (avisos) => avisos.isEmpty
              ? Text('Sin avisos por ahora.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
              : Column(children: [for (final a in avisos) _AnnouncementTile(a)]),
        ),
      ],
      ),
    );
  }

  void _openMembers(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Tus vecinos')),
          body: const MembersScreen(),
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget body, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body),
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.label,
    required this.value,
    required this.hint,
    required this.color,
    required this.bg,
  });
  final String label;
  final String value;
  final String hint;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: color)),
            Text(hint, style: TextStyle(color: color.withValues(alpha: 0.8))),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementTile extends StatelessWidget {
  const _AnnouncementTile(this.a);
  final Announcement a;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: AppTheme.primarySoft,
          child: Icon(Icons.campaign_outlined, color: AppTheme.primary),
        ),
        title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(a.content, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
