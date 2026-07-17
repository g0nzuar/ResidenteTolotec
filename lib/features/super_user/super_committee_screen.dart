import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/mexico.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/verification.dart';
import '../../models/committee.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Vista del super usuario sobre un comité: editar sus datos y ver su padrón.
class SuperCommitteeScreen extends ConsumerStatefulWidget {
  const SuperCommitteeScreen({super.key, required this.committee});
  final Committee committee;

  @override
  ConsumerState<SuperCommitteeScreen> createState() => _SuperCommitteeScreenState();
}

class _SuperCommitteeScreenState extends ConsumerState<SuperCommitteeScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.committee.name);
  late final TextEditingController _location = TextEditingController(text: widget.committee.location ?? '');
  late final TextEditingController _municipality = TextEditingController(text: widget.committee.municipality ?? '');
  late final TextEditingController _locality = TextEditingController(text: widget.committee.locality ?? '');
  late final TextEditingController _tariff =
      TextEditingController(text: widget.committee.tariffAmount.toStringAsFixed(0));
  late String? _state = widget.committee.state;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _municipality.dispose();
    _locality.dispose();
    _tariff.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El nombre no puede ir vacío')));
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = widget.committee.copyWith(
        name: name,
        location: _location.text.trim(),
        state: _state,
        municipality: _municipality.text.trim(),
        locality: _locality.text.trim(),
        tariffAmount: double.tryParse(_tariff.text.trim()) ?? widget.committee.tariffAmount,
      );
      await ref.read(committeeRepositoryProvider).update(updated);
      ref.invalidate(allCommitteesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Inmueble actualizado')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleVerify(Committee c) async {
    try {
      await ref.read(authRepositoryProvider).setCommitteeVerified(committeeId: c.id, verified: !c.isVerified);
      ref.invalidate(allCommitteesProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(!c.isVerified ? 'Inmueble verificado' : 'Verificación retirada')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.committee;
    final membersAsync = ref.watch(membersByCommitteeProvider(c.id));
    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: c.isVerified
                ? const VerifiedChip(label: 'Inmueble verificado')
                : const PendingChip(label: 'Por aprobar'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nombre del inmueble', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _state,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Estado', border: OutlineInputBorder()),
            items: [for (final s in mexicanStates) DropdownMenuItem(value: s, child: Text(s))],
            onChanged: (v) => setState(() => _state = v),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _municipality,
            decoration: const InputDecoration(labelText: 'Municipio', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _locality,
            decoration: const InputDecoration(labelText: 'Localidad / Colonia', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _location,
            decoration: const InputDecoration(labelText: 'Referencia adicional', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _tariff,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Cuota', border: OutlineInputBorder(), prefixText: '\$'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Guardar cambios'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _toggleVerify(c),
            icon: Icon(c.isVerified ? Icons.gpp_bad_outlined : Icons.verified_user_outlined),
            label: Text(c.isVerified ? 'Quitar verificación' : 'Verificar inmueble'),
          ),
          const Divider(height: 40),
          Text('Residentes del inmueble', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          membersAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
            error: (e, _) => Text('No se pudieron cargar: $e'),
            data: (members) => members.isEmpty
                ? Text('Sin residentes en el padrón.', style: TextStyle(color: Colors.grey[600]))
                : Column(
                    children: [
                      for (final m in members)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.primarySoft,
                              child: Text('${m.serviceNumber}',
                                  style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700)),
                            ),
                            title: Text(m.name),
                            subtitle: Text([
                              if (m.address != null && m.address!.isNotEmpty) m.address!,
                              m.debtLabel,
                            ].join(' · ')),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
