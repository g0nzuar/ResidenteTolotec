import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../common/role_profile_screen.dart';

/// Contenedor del Super Usuario (José): administración global y auditoría.
class SuperUserShell extends ConsumerStatefulWidget {
  const SuperUserShell({super.key});

  @override
  ConsumerState<SuperUserShell> createState() => _SuperUserShellState();
}

class _SuperUserShellState extends ConsumerState<SuperUserShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final bodies = <Widget>[
      const _GlobalDashboard(),
      const _CommitteesScreen(),
      const _AuditScreen(),
      Scaffold(appBar: AppBar(title: const Text('Mi perfil')), body: const RoleProfileScreen()),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: bodies),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.public_outlined), selectedIcon: Icon(Icons.public), label: 'Global'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Comités'),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'Auditoría'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}

class _GlobalDashboard extends ConsumerWidget {
  const _GlobalDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final committees = ref.watch(allCommitteesProvider).valueOrNull ?? const [];
    final payments = ref.watch(allPaymentsProvider).valueOrNull ?? const [];
    final recaudado = payments.where((p) => !p.isCancelled).fold<double>(0, (s, p) => s + p.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Panel global')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Vista de auditoría global', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          _StatCard(label: 'Comités registrados', value: '${committees.length}', icon: Icons.groups),
          _StatCard(label: 'Pagos registrados', value: '${payments.length}', icon: Icons.payments),
          _StatCard(label: 'Total recaudado', value: '\$${recaudado.toStringAsFixed(0)}', icon: Icons.account_balance_wallet),
        ],
      ),
    );
  }
}

class _CommitteesScreen extends ConsumerWidget {
  const _CommitteesScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final committeesAsync = ref.watch(allCommitteesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Comités')),
      body: committeesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
        data: (committees) => committees.isEmpty
            ? Center(child: Text('Sin comités.', style: TextStyle(color: Colors.grey[600])))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: committees.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final c = committees[i];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primarySoft,
                        child: Icon(c.isActive ? Icons.groups : Icons.block, color: AppTheme.primary),
                      ),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text([
                        if (c.location != null && c.location!.isNotEmpty) c.location!,
                        'Cuota \$${c.tariffAmount.toStringAsFixed(0)} ${c.billingFrequency.label.toLowerCase()}',
                        c.subscriptionTier.value,
                      ].join(' · ')),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _AuditScreen extends ConsumerWidget {
  const _AuditScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(allPaymentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Auditoría de pagos')),
      body: paymentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
        data: (payments) => payments.isEmpty
            ? Center(child: Text('Sin movimientos.', style: TextStyle(color: Colors.grey[600])))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: payments.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final p = payments[i];
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        p.isCancelled ? Icons.cancel : Icons.check_circle,
                        color: p.isCancelled ? Colors.grey : Colors.green,
                      ),
                      title: Text('\$${p.amount.toStringAsFixed(0)} · ${p.monthCovered}'),
                      subtitle: Text([
                        p.method.label,
                        '${p.paymentDate.day}/${p.paymentDate.month}/${p.paymentDate.year}',
                        if (p.isPendingSync) 'pendiente de sincronizar',
                        if (p.isCancelled) 'ANULADO: ${p.cancellationReason ?? ''}',
                      ].join(' · ')),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
        title: Text(label),
        trailing: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
