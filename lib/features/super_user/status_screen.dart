import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/committee.dart';
import '../../providers/data_providers.dart';
import 'bug_report_detail_screen.dart';

/// "Estado" del Superadmin: totales del sistema (encabezado fijo) + auditoría
/// de pagos y reportes de bug en dos segmentos embebidos abajo.
class StatusScreen extends ConsumerStatefulWidget {
  const StatusScreen({super.key});

  @override
  ConsumerState<StatusScreen> createState() => _StatusScreenState();
}

enum _StatusSegment { payments, bugs }

class _StatusScreenState extends ConsumerState<StatusScreen> {
  _StatusSegment _segment = _StatusSegment.payments;

  @override
  Widget build(BuildContext context) {
    final pendingBugs = ref.watch(pendingBugReportsCountProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Estado')),
      body: Column(
        children: [
          const _StatusHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SegmentedButton<_StatusSegment>(
              segments: [
                const ButtonSegment(
                    value: _StatusSegment.payments,
                    label: Text('Pagos'),
                    icon: Icon(Icons.fact_check_outlined)),
                ButtonSegment(
                  value: _StatusSegment.bugs,
                  label: const Text('Bugs'),
                  icon: Badge(
                    isLabelVisible: pendingBugs > 0,
                    backgroundColor: Colors.red,
                    label: Text('$pendingBugs'),
                    child: const Icon(Icons.bug_report_outlined),
                  ),
                ),
              ],
              selected: {_segment},
              onSelectionChanged: (s) => setState(() => _segment = s.first),
            ),
          ),
          Expanded(
            child: switch (_segment) {
              _StatusSegment.payments => const _PaymentsAuditList(),
              _StatusSegment.bugs => const _BugsList(),
            },
          ),
        ],
      ),
    );
  }
}

/// Totales del sistema (solo lectura, siempre visibles arriba). Se omite el
/// uso de BD de Supabase/Firebase: requeriría un token de Management API que
/// nunca debe vivir dentro de la app móvil.
class _StatusHeader extends ConsumerWidget {
  const _StatusHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final committees = ref.watch(allCommitteesProvider).valueOrNull ?? const [];
    final users = ref.watch(allUsersProvider).valueOrNull ?? const [];
    final payments = ref.watch(allPaymentsProvider).valueOrNull ?? const [];
    final recaudado = payments.where((p) => !p.isCancelled).fold<double>(0, (s, p) => s + p.amount);
    final occ = ref.watch(globalOccupancyProvider).valueOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _StatChip(icon: Icons.groups, value: '${committees.length}', label: 'Inmuebles'),
            _StatChip(icon: Icons.person_outline, value: '${users.length}', label: 'Cuentas'),
            _StatChip(
              icon: Icons.bed_outlined,
              value: occ == null ? '—' : '${(occ.$1 / occ.$2 * 100).round()}%',
              label: 'Ocupación',
            ),
            _StatChip(icon: Icons.payments, value: '${payments.length}', label: 'Pagos'),
            _StatChip(icon: Icons.account_balance_wallet, value: '\$${recaudado.toStringAsFixed(0)}', label: 'Recaudado'),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(right: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: 11.5, color: Colors.grey[600])),
            ]),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

/// Auditoría de pagos: todos los pagos del sistema, filtrables por inmueble
/// (movida aquí desde el antiguo tab "Auditoría").
class _PaymentsAuditList extends ConsumerStatefulWidget {
  const _PaymentsAuditList();

  @override
  ConsumerState<_PaymentsAuditList> createState() => _PaymentsAuditListState();
}

class _PaymentsAuditListState extends ConsumerState<_PaymentsAuditList> {
  String? _committeeFilter; // null = todos

  @override
  Widget build(BuildContext context) {
    final paymentsAsync = ref.watch(allPaymentsProvider);
    final committeesById = <String, Committee>{
      for (final c in ref.watch(allCommitteesProvider).valueOrNull ?? const <Committee>[]) c.id: c,
    };
    final methodLabels = {
      for (final m in ref.watch(paymentMethodsProvider).valueOrNull ?? const []) m.code: m.label,
    };
    return paymentsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
      data: (allPayments) {
        final payments = _committeeFilter == null
            ? allPayments
            : allPayments.where((p) => p.committeeId == _committeeFilter).toList();
        final committees = committeesById.values.toList()..sort((a, b) => a.name.compareTo(b.name));
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: DropdownButtonFormField<String?>(
                initialValue: _committeeFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Filtrar por inmueble',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.filter_list),
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Todos los inmuebles')),
                  for (final c in committees) DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _committeeFilter = v),
              ),
            ),
            Expanded(
              child: payments.isEmpty
                  ? Center(child: Text('Sin movimientos.', style: TextStyle(color: Colors.grey[600])))
                  : RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(allPaymentsProvider);
                        ref.invalidate(allCommitteesProvider);
                      },
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: payments.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final p = payments[i];
                          final committeeName = committeesById[p.committeeId]?.name ?? 'Inmueble';
                          return Card(
                            child: ListTile(
                              leading: Icon(
                                p.isCancelled ? Icons.cancel : Icons.check_circle,
                                color: p.isCancelled ? Colors.grey : Colors.green,
                              ),
                              isThreeLine: true,
                              title: Text('\$${p.amount.toStringAsFixed(0)} · ${p.monthCovered}'),
                              subtitle: Text([
                                committeeName,
                                methodLabels[p.method] ?? p.method,
                                '${p.paymentDate.day}/${p.paymentDate.month}/${p.paymentDate.year}',
                                if (p.isPendingSync) 'pendiente de sincronizar',
                                if (p.isCancelled) 'ANULADO: ${p.cancellationReason ?? ''}',
                              ].join(' · ')),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Reportes de error de cualquier rol, pendientes primero.
class _BugsList extends ConsumerWidget {
  const _BugsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(allBugReportsProvider);
    final users = ref.watch(allUsersProvider).valueOrNull ?? const [];
    final namesById = {for (final u in users) u.id: u.name};
    final rolesById = {
      for (final u in users) u.id: (u.isSuperUser ? 'Superadmin' : u.roleDefault.label),
    };

    return reportsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
      data: (reports) => reports.isEmpty
          ? Center(
              child: Text('Sin reportes de error.', style: TextStyle(color: Colors.grey[600])))
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(allBugReportsProvider);
                ref.invalidate(allUsersProvider);
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: reports.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) => BugReportTile(
                  report: reports[i],
                  reporterName: namesById[reports[i].reporterId] ?? 'Usuario',
                  reporterRole: rolesById[reports[i].reporterId],
                ),
              ),
            ),
    );
  }
}
