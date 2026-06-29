import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/verification.dart';
import '../../models/app_user.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../models/legal_document.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../common/role_profile_screen.dart';
import 'super_committee_screen.dart';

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

    final pendingInes = ref.watch(pendingInesCountProvider);
    final pendingCommittees = ref.watch(pendingCommitteesCountProvider);

    return Scaffold(
      body: IndexedStack(index: _index, children: bodies),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.public_outlined), selectedIcon: Icon(Icons.public), label: 'Global'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingCommittees > 0,
              backgroundColor: Colors.orange,
              label: Text('$pendingCommittees'),
              child: const Icon(Icons.groups_outlined),
            ),
            selectedIcon: const Icon(Icons.groups),
            label: 'Comités',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingInes > 0,
              backgroundColor: Colors.orange,
              label: Text('$pendingInes'),
              child: const Icon(Icons.manage_accounts_outlined),
            ),
            selectedIcon: const Icon(Icons.manage_accounts),
            label: 'Cuentas',
          ),
          const NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'Auditoría'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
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
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(allCommitteesProvider);
          ref.invalidate(allPaymentsProvider);
          ref.invalidate(allUsersProvider);
        },
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Vista de auditoría global', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          _StatCard(label: 'Comités registrados', value: '${committees.length}', icon: Icons.groups),
          _StatCard(label: 'Pagos registrados', value: '${payments.length}', icon: Icons.payments),
          _StatCard(label: 'Total recaudado', value: '\$${recaudado.toStringAsFixed(0)}', icon: Icons.account_balance_wallet),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.gavel_outlined, color: AppTheme.primary),
              title: const Text('Textos legales'),
              subtitle: const Text('Términos, Privacidad y Deslinde (los acepta cada usuario al registrarse)'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LegalDocsEditorScreen()),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Editor de los 3 textos legales (solo super usuario).
class LegalDocsEditorScreen extends ConsumerWidget {
  const LegalDocsEditorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docsAsync = ref.watch(legalDocumentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Textos legales')),
      body: docsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
        data: (docs) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final d in docs)
              Card(
                child: ListTile(
                  leading: Icon(
                    d.content.trim().isEmpty ? Icons.warning_amber_rounded : Icons.description_outlined,
                    color: d.content.trim().isEmpty ? Colors.orange : AppTheme.primary,
                  ),
                  title: Text(d.title.isEmpty ? d.docType : d.title),
                  subtitle: Text(d.content.trim().isEmpty ? 'Sin contenido (pendiente)' : 'v${d.version}'),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => _LegalDocEditScreen(doc: d)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LegalDocEditScreen extends ConsumerStatefulWidget {
  const _LegalDocEditScreen({required this.doc});
  final LegalDocument doc;

  @override
  ConsumerState<_LegalDocEditScreen> createState() => _LegalDocEditScreenState();
}

class _LegalDocEditScreenState extends ConsumerState<_LegalDocEditScreen> {
  late final TextEditingController _title = TextEditingController(text: widget.doc.title);
  late final TextEditingController _content = TextEditingController(text: widget.doc.content);
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).updateLegalDocument(
            docType: widget.doc.docType,
            title: _title.text.trim(),
            content: _content.text.trim(),
          );
      ref.invalidate(legalDocumentsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Texto guardado')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.doc.title.isEmpty ? widget.doc.docType : widget.doc.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Título', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _content,
            maxLines: 18,
            decoration: const InputDecoration(
              labelText: 'Contenido',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Guardar'),
          ),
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
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(allCommitteesProvider),
        child: committeesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
        data: (committees) => committees.isEmpty
            ? ListView(children: [
                const SizedBox(height: 160),
                Center(child: Text('Sin comités.', style: TextStyle(color: Colors.grey[600]))),
              ])
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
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
                      ].join(' · ')),
                      trailing: c.isVerified
                          ? const VerifiedChip(label: 'Verificado')
                          : const PendingChip(label: 'Por aprobar'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => SuperCommitteeScreen(committee: c)),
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

class _AuditScreen extends ConsumerStatefulWidget {
  const _AuditScreen();

  @override
  ConsumerState<_AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<_AuditScreen> {
  String? _committeeFilter; // null = todos

  @override
  Widget build(BuildContext context) {
    final paymentsAsync = ref.watch(allPaymentsProvider);
    final committeesById = <String, Committee>{
      for (final c in ref.watch(allCommitteesProvider).valueOrNull ?? const <Committee>[]) c.id: c,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Auditoría de pagos')),
      body: paymentsAsync.when(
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: DropdownButtonFormField<String?>(
                  initialValue: _committeeFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Filtrar por comité',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.filter_list),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Todos los comités')),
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
                            final committeeName = committeesById[p.committeeId]?.name ?? 'Comité';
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
              ),
            ],
          );
        },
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
    final committeesById = <String, Committee>{
      for (final c in ref.watch(allCommitteesProvider).valueOrNull ?? const <Committee>[]) c.id: c,
    };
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
                        isThreeLine: u.ineStatus == IdentityStatus.pending ||
                            (u.activeCommitteeId != null && committeesById[u.activeCommitteeId] != null),
                        title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text([
                              if (u.email != null && u.email!.isNotEmpty) u.email!,
                              if (u.phone.isNotEmpty) u.phone,
                            ].join(' · ')),
                            if (u.activeCommitteeId != null && committeesById[u.activeCommitteeId] != null)
                              Text('Comité: ${committeesById[u.activeCommitteeId]!.name}',
                                  style: TextStyle(fontSize: 12.5, color: Colors.grey[600])),
                            if (u.ineStatus == IdentityStatus.pending)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.badge_outlined, size: 15, color: Colors.orange.shade800),
                                    const SizedBox(width: 4),
                                    Text('INE por revisar',
                                        style: TextStyle(
                                            color: Colors.orange.shade800, fontWeight: FontWeight.w700, fontSize: 12.5)),
                                  ],
                                ),
                              ),
                          ],
                        ),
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
          if (widget.user.isStaff && widget.user.ineSubmitted) ...[
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 8),
            _IneReviewSection(user: widget.user),
          ],
          Builder(builder: (_) {
            final all = ref.watch(allCommitteesProvider).valueOrNull ?? const <Committee>[];
            final byId = <String, Committee>{
              for (final c in all.where((c) => c.adminId == widget.user.id)) c.id: c,
              if (widget.user.activeCommitteeId != null)
                for (final c in all.where((c) => c.id == widget.user.activeCommitteeId)) c.id: c,
            };
            final shown = byId.values.toList();
            if (shown.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 8),
                const Text('Comités de esta cuenta', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 8),
                for (final c in shown)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.groups_outlined, color: AppTheme.primary),
                      title: Text(c.name),
                      subtitle: Text(c.adminId == widget.user.id ? 'Tesorero' : 'Miembro'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => SuperCommitteeScreen(committee: c)),
                      ),
                    ),
                  ),
              ],
            );
          }),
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

/// Revisión de la INE de un usuario staff por el super usuario: ver ambas
/// imágenes (URL firmada) y aprobar o rechazar.
class _IneReviewSection extends ConsumerStatefulWidget {
  const _IneReviewSection({required this.user});
  final AppUser user;

  @override
  ConsumerState<_IneReviewSection> createState() => _IneReviewSectionState();
}

class _IneReviewSectionState extends ConsumerState<_IneReviewSection> {
  bool _working = false;

  Future<void> _review(bool approved) async {
    String? reason;
    if (!approved) {
      final ctrl = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Rechazar INE'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Motivo (lo verá la persona)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Rechazar')),
          ],
        ),
      );
      ctrl.dispose();
      if (reason == null) return;
    }
    setState(() => _working = true);
    try {
      await ref.read(authRepositoryProvider).reviewIne(
            userId: widget.user.id,
            approved: approved,
            reason: reason,
          );
      ref.invalidate(allUsersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(approved ? 'INE aprobada' : 'INE rechazada')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _working = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Identidad (INE)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(width: 8),
            if (u.ineApproved)
              const VerifiedChip(label: 'Verificada')
            else
              PendingChip(label: u.ineStatus.label),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _IneImage(path: u.ineFrontPath, label: 'Frente')),
            const SizedBox(width: 10),
            Expanded(child: _IneImage(path: u.ineBackPath, label: 'Reverso')),
          ],
        ),
        const SizedBox(height: 12),
        if (_working)
          const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
        else
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.green.shade600),
                  onPressed: u.ineApproved ? null : () => _review(true),
                  icon: const Icon(Icons.check),
                  label: const Text('Aprobar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _review(false),
                  icon: const Icon(Icons.close),
                  label: const Text('Rechazar'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Imagen de INE cargada con URL firmada (bucket privado). Tap = pantalla completa.
class _IneImage extends ConsumerWidget {
  const _IneImage({required this.path, required this.label});
  final String? path;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (path == null || path!.isEmpty) {
      return _box(child: Text(label, style: const TextStyle(color: Colors.grey)));
    }
    return FutureBuilder<String>(
      future: ref.read(authRepositoryProvider).ineSignedUrl(path!),
      builder: (context, snap) {
        if (!snap.hasData) return _box(child: const CircularProgressIndicator(strokeWidth: 2));
        final url = snap.data!;
        return GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => Dialog(
              child: InteractiveViewer(child: Image.network(url)),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(url, height: 110, width: double.infinity, fit: BoxFit.cover),
          ),
        );
      },
    );
  }

  Widget _box({required Widget child}) => Container(
        height: 110,
        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
        alignment: Alignment.center,
        child: child,
      );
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
