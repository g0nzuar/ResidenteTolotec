import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Resumen de un administrador para el super usuario: sus inmuebles y cuántos
/// residentes/auxiliares tiene cada uno.
class AdminSummary {
  const AdminSummary({
    required this.admin,
    required this.committees,
    required this.residentesByCommittee,
    required this.auxiliaresByCommittee,
  });

  final AppUser admin;
  final List<Committee> committees;
  final Map<String, int> residentesByCommittee;
  final Map<String, int> auxiliaresByCommittee;

  int get totalResidentes =>
      committees.fold(0, (s, c) => s + (residentesByCommittee[c.id] ?? 0));
  int get totalAuxiliares =>
      committees.fold(0, (s, c) => s + (auxiliaresByCommittee[c.id] ?? 0));
}

/// Cruza cuentas + inmuebles + conteo de residentes/auxiliares en un listado
/// de admins.
final adminSummariesProvider = FutureProvider.autoDispose<List<AdminSummary>>((ref) async {
  final users = await ref.watch(allUsersProvider.future);
  final committees = await ref.watch(allCommitteesProvider.future);
  final residentCounts = await ref.watch(memberCountsProvider.future);
  final staffCounts = await ref.watch(staffCountsProvider.future);

  final byAdmin = <String, List<Committee>>{};
  for (final c in committees.where((c) => !c.isArchived)) {
    (byAdmin[c.adminId] ??= []).add(c);
  }

  final admins = users
      .where((u) => u.roleDefault == UserRole.admin && !u.isSuperUser)
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  return admins
      .map((u) => AdminSummary(
            admin: u,
            // Copia modificable (el fallback const [] no se puede ordenar).
            committees: [...?byAdmin[u.id]]..sort((a, b) => a.name.compareTo(b.name)),
            residentesByCommittee: residentCounts,
            auxiliaresByCommittee: staffCounts,
          ))
      .toList();
});

/// Listado de administradores (super usuario): inmuebles y residentes/
/// auxiliares por cada uno, con acción de inhabilitar/reactivar (congela sus
/// inmuebles). [embedded] oculta su propio AppBar cuando vive dentro de
/// `GlobalScreen`.
class AdminsScreen extends ConsumerWidget {
  const AdminsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminSummariesProvider);
    return Scaffold(
      appBar: embedded ? null : AppBar(title: const Text('Administradores')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
        data: (admins) => admins.isEmpty
            ? ListView(children: [
                const SizedBox(height: 160),
                Center(child: Text('Sin administradores.', style: TextStyle(color: Colors.grey[600]))),
              ])
            : RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(allUsersProvider);
                  ref.invalidate(allCommitteesProvider);
                  ref.invalidate(memberCountsProvider);
                  ref.invalidate(staffCountsProvider);
                },
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: admins.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) =>
                      i == 0 ? _StatusSummary(admins: admins) : _AdminCard(summary: admins[i - 1]),
                ),
              ),
      ),
    );
  }
}

class _AdminCard extends ConsumerStatefulWidget {
  const _AdminCard({required this.summary});
  final AdminSummary summary;

  @override
  ConsumerState<_AdminCard> createState() => _AdminCardState();
}

class _AdminCardState extends ConsumerState<_AdminCard> {
  bool _working = false;

  Future<void> _toggleSuspend() async {
    final s = widget.summary;
    final suspend = !s.admin.isSuspended;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(suspend ? 'Inhabilitar administrador' : 'Reactivar administrador'),
        content: Text(suspend
            ? '${s.admin.name} y sus ${s.committees.length} inmueble(s) quedarán en SOLO LECTURA: '
                'nadie podrá registrar pagos, avisos ni cambios hasta reactivarlo. Se le avisará.'
            : 'Se reactiva a ${s.admin.name}: él y sus inmuebles vuelven a operar con normalidad. Se le avisará.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: suspend ? FilledButton.styleFrom(backgroundColor: Colors.red.shade600) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(suspend ? 'Inhabilitar' : 'Reactivar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      await ref.read(authRepositoryProvider).setUserSuspended(userId: s.admin.id, suspended: suspend);
      ref.invalidate(allUsersProvider);
      ref.invalidate(allCommitteesProvider);
      ref.invalidate(adminSummariesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(suspend ? 'Administrador inhabilitado' : 'Administrador reactivado')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final suspended = s.admin.isSuspended;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: suspended ? Colors.red.shade50 : AppTheme.primarySoft,
              child: Icon(suspended ? Icons.block : Icons.person,
                  color: suspended ? Colors.red.shade700 : AppTheme.primary),
            ),
            title: Text(s.admin.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s.admin.email != null && s.admin.email!.isNotEmpty)
                  Text(s.admin.email!, style: TextStyle(color: Colors.grey[600], fontSize: 12.5)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _MiniChip(icon: Icons.home_work_outlined, label: '${s.committees.length} inmueble(s)'),
                    _MiniChip(icon: Icons.badge_outlined, label: '${s.totalAuxiliares} auxiliar(es)'),
                    _MiniChip(icon: Icons.people_outline, label: '${s.totalResidentes} residente(s)'),
                    if (suspended)
                      const _MiniChip(icon: Icons.block, label: 'Inhabilitado', danger: true),
                  ],
                ),
              ],
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            children: [
              if (s.committees.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Sin inmuebles registrados.'),
                )
              else
                for (final c in s.committees)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.home_outlined, color: AppTheme.primary),
                    title: Text(c.name),
                    trailing: Text(
                        '1 admin · ${s.auxiliaresByCommittee[c.id] ?? 0} aux · ${s.residentesByCommittee[c.id] ?? 0} res.',
                        style: TextStyle(color: Colors.grey[700], fontSize: 12.5)),
                  ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: _working
                    ? const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
                    : suspended
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: Colors.green.shade600),
                            onPressed: _toggleSuspend,
                            icon: const Icon(Icons.play_circle_outline),
                            label: const Text('Reactivar administrador'),
                          )
                        : OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
                            onPressed: _toggleSuspend,
                            icon: const Icon(Icons.block),
                            label: const Text('Inhabilitar administrador'),
                          ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Review rápida del estatus de la app: totales de administradores, inmuebles y
/// residentes (y cuántos admins están inhabilitados).
class _StatusSummary extends StatelessWidget {
  const _StatusSummary({required this.admins});
  final List<AdminSummary> admins;

  @override
  Widget build(BuildContext context) {
    final totalAdmins = admins.length;
    final totalInmuebles = admins.fold<int>(0, (s, a) => s + a.committees.length);
    final totalAuxiliares = admins.fold<int>(0, (s, a) => s + a.totalAuxiliares);
    final totalResidentes = admins.fold<int>(0, (s, a) => s + a.totalResidentes);
    final inhabilitados = admins.where((a) => a.admin.isSuspended).length;

    return Card(
      color: AppTheme.primarySoft,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Estatus de la app', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            Row(
              children: [
                _Stat(value: '$totalAdmins', label: 'Admins', icon: Icons.manage_accounts_outlined),
                _Stat(value: '$totalInmuebles', label: 'Inmuebles', icon: Icons.home_work_outlined),
                _Stat(value: '$totalAuxiliares', label: 'Auxiliares', icon: Icons.badge_outlined),
                _Stat(value: '$totalResidentes', label: 'Residentes', icon: Icons.people_outline),
              ],
            ),
            if (inhabilitados > 0) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.block, size: 15, color: Colors.red.shade700),
                  const SizedBox(width: 6),
                  Text('$inhabilitados inhabilitado(s)',
                      style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600, fontSize: 13)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.icon});
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppTheme.primary, size: 26),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.primary)),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: Colors.grey[700])),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icon, required this.label, this.danger = false});
  final IconData icon;
  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? Colors.red.shade700 : AppTheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: danger ? Colors.red.shade50 : AppTheme.primarySoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
        ],
      ),
    );
  }
}
