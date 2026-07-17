import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/announcement.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../models/member.dart';
import '../../models/room.dart';
import 'announcements_meetings_screen.dart';
import 'collected_payments_screen.dart';
import 'members_screen.dart';
import 'payments_expenses_screen.dart';
import 'reports_screen.dart';
import 'residents_directory_screen.dart';
import 'rooms_screen.dart';

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
];

/// Inicio del administrador: resumen del mes con tarjetas que abren su detalle
/// (cobros, quién debe, al corriente), accesos rápidos y avisos recientes.
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final membersAsync = ref.watch(membersProvider);
    final paymentsAsync = ref.watch(committeePaymentsProvider);
    final announcementsAsync = ref.watch(announcementsProvider);
    final now = DateTime.now();
    final mesActual = _meses[now.month - 1];

    // Solo los cobros de ESTE mes (la tarjeta lo promete y su listado también).
    final collected = paymentsAsync.maybeWhen(
      data: (p) => p
          .where((e) =>
              e.paymentDate.toLocal().year == now.year &&
              e.paymentDate.toLocal().month == now.month)
          .fold<double>(0, (s, e) => s + e.amount),
      orElse: () => 0.0,
    );
    final paymentsCount = paymentsAsync.maybeWhen(
      data: (p) => p
          .where((e) =>
              e.paymentDate.toLocal().year == now.year &&
              e.paymentDate.toLocal().month == now.month)
          .length,
      orElse: () => 0,
    );
    final delinquents = membersAsync.maybeWhen(
      data: (m) => m.where((e) => e.isDelinquent).length,
      orElse: () => 0,
    );
    final upToDate = membersAsync.maybeWhen(
      data: (m) => m.where((e) => e.isUpToDate).length,
      orElse: () => 0,
    );
    // Ocupación de habitaciones (mismo criterio que la pestaña Administrar).
    final rooms = ref.watch(roomsProvider).valueOrNull ?? const <Room>[];
    final occupiedRoomIds = {
      for (final m in membersAsync.valueOrNull ?? const <Member>[])
        if (m.roomId != null) m.roomId,
    };
    final occupancy = rooms.isEmpty ? null : (occupiedRoomIds.length / rooms.length * 100).round();
    final pendientesSync = ref.watch(syncRunnerProvider)?.pendingCount ?? 0;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(membersProvider);
        ref.invalidate(committeePaymentsProvider);
        ref.invalidate(announcementsProvider);
        ref.invalidate(committeeAnomaliesProvider);
        ref.invalidate(myNotificationsProvider);
        ref.invalidate(roomsProvider);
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
        Text('Estado del inmueble', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),

        // Pareja de fichas (como en Administrar): cobrado este mes → listado de
        // cobros, y % de ocupación de habitaciones → catálogo de habitaciones.
        // IntrinsicHeight: `stretch` directo dentro del ListView truena el layout.
        IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Card(
                margin: EdgeInsets.zero,
                color: AppTheme.primary,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CollectedPaymentsScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Cobrado este mes',
                                  style: theme.textTheme.titleSmall?.copyWith(color: Colors.white70)),
                            ),
                            const Icon(Icons.chevron_right, color: Colors.white54, size: 20),
                          ],
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          child: Text('\$${collected.toStringAsFixed(0)}',
                              style: theme.textTheme.displaySmall?.copyWith(color: Colors.white)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$paymentsCount ${paymentsCount == 1 ? 'pago' : 'pagos'} · toca para ver',
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RoomsScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.bed_outlined, color: AppTheme.primary),
                        const SizedBox(height: 6),
                        Text('Ocupación',
                            style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
                        FittedBox(
                          child: Text(
                            occupancy == null ? '—' : '$occupancy%',
                            style: const TextStyle(
                                fontSize: 28, fontWeight: FontWeight.w800, color: AppTheme.primary),
                          ),
                        ),
                        Text(
                          rooms.isEmpty
                              ? 'Sin habitaciones'
                              : '${occupiedRoomIds.length} de ${rooms.length} ocupadas',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          ),
        ),
        const SizedBox(height: 12),

        // Dos tarjetas: al corriente / deben → abren el directorio filtrado.
        Row(
          children: [
            Expanded(
              child: _MiniCard(
                label: 'Al corriente',
                value: '$upToDate',
                hint: 'Toca para ver',
                color: Colors.green.shade700,
                bg: Colors.green.shade50,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const ResidentsDirectoryScreen(initialDelinquent: false)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniCard(
                label: 'Deben',
                value: '$delinquents',
                hint: 'Toca para ver',
                color: Colors.red.shade700,
                bg: Colors.red.shade50,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const ResidentsDirectoryScreen(initialDelinquent: true)),
                ),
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
              child: _QuickAction(
                icon: Icons.people,
                label: 'Tus residentes',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ResidentsDirectoryScreen()),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickAction(
                icon: Icons.auto_graph,
                label: 'Reportes',
                onTap: () => _push(context, const ReportsScreen(), 'Reportes'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.event_note,
                label: 'Avisos y reuniones',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AnnouncementsMeetingsScreen()),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickAction(
                icon: Icons.paid,
                label: 'Pagos y gastos',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PaymentsExpensesScreen()),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Avisos recientes', style: theme.textTheme.titleMedium),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AnnouncementsMeetingsScreen()),
              ),
              child: const Text('Ver todos'),
            ),
          ],
        ),
        const SizedBox(height: 4),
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
          appBar: AppBar(title: const Text('Tus residentes')),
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

/// Acceso rápido como tarjeta grande (Stitch v2: ícono en cuadro tintado +
/// etiqueta debajo), táctil y legible para dedos grandes.
class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 26),
              ),
              const SizedBox(height: 12),
              Text(label,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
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
    this.onTap,
  });
  final String label;
  final String value;
  final String hint;
  final Color color;
  final Color bg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(label,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color)),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: color.withValues(alpha: 0.6)),
                ],
              ),
              const SizedBox(height: 4),
              Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: color)),
              Text(hint, style: TextStyle(color: color.withValues(alpha: 0.8))),
            ],
          ),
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
