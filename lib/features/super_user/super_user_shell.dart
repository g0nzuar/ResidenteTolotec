import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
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
      const UsersAdminScreen(),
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
          NavigationDestination(icon: Icon(Icons.manage_accounts_outlined), selectedIcon: Icon(Icons.manage_accounts), label: 'Cuentas'),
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

/// Administración de cuentas (solo super usuario): lista todas las cuentas y
/// permite editar su rol y datos básicos.
class UsersAdminScreen extends ConsumerWidget {
  const UsersAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(allUsersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cuentas')),
      body: usersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
        data: (users) => users.isEmpty
            ? Center(child: Text('Sin cuentas.', style: TextStyle(color: Colors.grey[600])))
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(allUsersProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: users.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final u = users[i];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.primarySoft,
                          child: Icon(
                            u.isSuperUser ? Icons.shield : Icons.person,
                            color: AppTheme.primary,
                          ),
                        ),
                        title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text([
                          if (u.email != null && u.email!.isNotEmpty) u.email!,
                          if (u.phone.isNotEmpty) u.phone,
                        ].join(' · ')),
                        trailing: Chip(
                          label: Text(u.isSuperUser ? 'Super usuario' : u.roleDefault.label),
                          backgroundColor: u.isSuperUser ? Colors.amber.shade50 : AppTheme.primarySoft,
                          labelStyle: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => EditUserScreen(user: u)),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

/// Edición de una cuenta por el super usuario: rol (solo Vecino/Vocal/Tesorero)
/// y datos básicos (nombre, correo, teléfono). No otorga ni quita Super usuario.
class EditUserScreen extends ConsumerStatefulWidget {
  const EditUserScreen({super.key, required this.user});
  final AppUser user;

  @override
  ConsumerState<EditUserScreen> createState() => _EditUserScreenState();
}

class _EditUserScreenState extends ConsumerState<EditUserScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.user.name);
  late final TextEditingController _email = TextEditingController(text: widget.user.email ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.user.phone);
  late UserRole _role = widget.user.roleDefault;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El nombre no puede quedar vacío')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).adminUpdateUser(
            userId: widget.user.id,
            name: name,
            email: _email.text.trim(),
            phone: _phone.text.trim(),
            role: widget.user.isSuperUser ? null : _role,
          );
      ref.invalidate(allUsersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cuenta actualizada')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSuper = widget.user.isSuperUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Editar cuenta')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Correo', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Teléfono', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          if (isSuper)
            Card(
              color: Colors.amber.shade50,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.shield, color: Colors.amber),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('Cuenta de Super usuario. Su rol no se cambia desde aquí.'),
                    ),
                  ],
                ),
              ),
            )
          else
            DropdownButtonFormField<UserRole>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Rol', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: UserRole.member, child: Text('Vecino')),
                DropdownMenuItem(value: UserRole.vocal, child: Text('Vocal')),
                DropdownMenuItem(value: UserRole.admin, child: Text('Tesorero')),
              ],
              onChanged: (v) => setState(() => _role = v ?? _role),
            ),
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Guardar cambios'),
          ),
        ],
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
