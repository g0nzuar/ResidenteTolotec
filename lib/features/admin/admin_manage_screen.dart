import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../../providers/session_providers.dart';
import 'committee_settings_screen.dart';
import 'join_requests_screen.dart';
import 'my_committees_screen.dart';
import 'reminder_settings_screen.dart';
import 'rooms_screen.dart';

/// Pestaña "Administrar" (Stitch v2): tarjeta del inmueble activo arriba, la
/// gestión del inmueble como lista de accesos y, abajo, dos tarjetas con la
/// ocupación de habitaciones y lo cobrado en el mes.
class AdminManageScreen extends ConsumerWidget {
  const AdminManageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;

    // Ocupación: habitaciones del inmueble con residente asignado.
    final rooms = ref.watch(roomsProvider).valueOrNull ?? const [];
    final members = ref.watch(membersProvider).valueOrNull ?? const [];
    final occupiedRoomIds = {for (final m in members) if (m.roomId != null) m.roomId};
    final occupancy = rooms.isEmpty ? null : (occupiedRoomIds.length / rooms.length * 100).round();

    // Cobrado este mes (mismo criterio que el inicio).
    final now = DateTime.now();
    final collected = (ref.watch(committeePaymentsProvider).valueOrNull ?? const [])
        .where((p) =>
            p.paymentDate.toLocal().year == now.year && p.paymentDate.toLocal().month == now.month)
        .fold<double>(0, (s, p) => s + p.amount);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Administrar', style: theme.textTheme.headlineSmall),
        Text('Todo lo de tus inmuebles en un solo lugar',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),

        // Inmueble activo: tocarlo abre "Mis inmuebles" para cambiarlo.
        Card(
          color: AppTheme.primary,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _push(context, const MyCommitteesScreen()),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('Activo',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    committee?.name ?? 'Tu inmueble',
                    style: theme.textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  const Text('Toca para cambiar de inmueble',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        Card(
          child: Column(
            children: [
              _ManageTile(
                icon: Icons.add_home_work_outlined,
                title: 'Mis inmuebles',
                subtitle: 'Cambiar de inmueble o crear otro',
                onTap: () => _push(context, const MyCommitteesScreen()),
              ),
              const Divider(height: 1),
              _ManageTile(
                icon: Icons.villa_outlined,
                title: 'Datos del inmueble',
                subtitle: 'Nombre, dirección y datos generales',
                onTap: () => _push(context, const CommitteeSettingsScreen()),
              ),
              const Divider(height: 1),
              _ManageTile(
                icon: Icons.meeting_room_outlined,
                title: 'Habitaciones del inmueble',
                subtitle: 'Unidades para asignar a tus residentes',
                onTap: () => _push(context, const RoomsScreen()),
              ),
              const Divider(height: 1),
              _ManageTile(
                icon: Icons.notifications_active_outlined,
                title: 'Recordatorios de renta',
                subtitle: 'Con cuántos días de anticipación avisar el vencimiento',
                onTap: () => _push(context, const ReminderSettingsScreen()),
              ),
              const Divider(height: 1),
              _ManageTile(
                icon: Icons.person_add_alt,
                title: 'Solicitudes para unirse',
                subtitle: 'Aprobar residentes que quieren unirse al inmueble',
                onTap: () => _push(context, const JoinRequestsScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Resumen del inmueble activo: ocupación y cobrado del mes.
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.bed_outlined,
                label: 'Ocupación',
                value: occupancy == null ? '—' : '$occupancy%',
                hint: rooms.isEmpty
                    ? 'Sin habitaciones aún'
                    : '${occupiedRoomIds.length} de ${rooms.length} ocupadas',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.payments_outlined,
                label: 'Cobrado este mes',
                value: '\$${collected.toStringAsFixed(0)}',
                hint: committee?.name ?? '',
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }
}

/// Fila de acceso con el ícono en cuadro tintado (Stitch v2) y chevron.
class _ManageTile extends StatelessWidget {
  const _ManageTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppTheme.primary),
      ),
      title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
  });
  final IconData icon;
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.primary),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13.5)),
            FittedBox(
              child: Text(value,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppTheme.primary)),
            ),
            Text(hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
