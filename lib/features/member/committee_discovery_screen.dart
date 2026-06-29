import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/mexico.dart';
import '../../core/theme/app_theme.dart';
import '../../models/join_request.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// El vecino descubre comités y solicita seguirlos (un vecino puede tener
/// propiedades en distintas localidades = distintos comités).
class CommitteeDiscoveryScreen extends ConsumerStatefulWidget {
  const CommitteeDiscoveryScreen({super.key});

  @override
  ConsumerState<CommitteeDiscoveryScreen> createState() => _CommitteeDiscoveryScreenState();
}

class _CommitteeDiscoveryScreenState extends ConsumerState<CommitteeDiscoveryScreen> {
  String? _state;
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(discoverCommitteesProvider((state: _state, search: _search)));
    ref.invalidate(myMemberCommitteesProvider);
  }

  Future<void> _follow(DiscoverableCommittee c) async {
    final user = ref.read(sessionProvider);
    try {
      await ref.read(authRepositoryProvider).requestToJoin(committeeId: c.id, name: user?.name);
      _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solicitud enviada. El tesorero la revisará.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  Future<void> _cancel(DiscoverableCommittee c) async {
    try {
      await ref.read(authRepositoryProvider).cancelJoinRequest(c.id);
      _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Solicitud cancelada.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  Future<void> _unfollow(DiscoverableCommittee c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dejar de seguir'),
        content: Text('Dejarás de ver "${c.name}" desde tu cuenta. Tu historial se '
            'conserva y puedes volver a seguirlo después.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Dejar de seguir')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(authRepositoryProvider).unfollowCommittee(c.id);
      _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dejaste de seguir el comité.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = (state: _state, search: _search);
    final listAsync = ref.watch(discoverCommitteesProvider(args));
    return Scaffold(
      appBar: AppBar(title: const Text('Comités')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Buscar por nombre, municipio o localidad',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _search = v.trim()),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: _state,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Estado',
                    prefixIcon: Icon(Icons.place_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Todos los estados')),
                    for (final s in mexicanStates) DropdownMenuItem<String?>(value: s, child: Text(s)),
                  ],
                  onChanged: (v) => setState(() => _state = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: listAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
              data: (committees) => committees.isEmpty
                  ? Center(child: Text('No hay comités con ese filtro.', style: TextStyle(color: Colors.grey[600])))
                  : RefreshIndicator(
                      onRefresh: () async => ref.invalidate(discoverCommitteesProvider(args)),
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: committees.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final c = committees[i];
                          return Card(
                            child: ListTile(
                              isThreeLine: c.locationLabel.isNotEmpty,
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primarySoft,
                                child: Icon(
                                  c.isVerified ? Icons.verified : Icons.water_drop_outlined,
                                  color: c.isVerified ? Colors.green.shade600 : AppTheme.primary,
                                ),
                              ),
                              title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (c.locationLabel.isNotEmpty) Text(c.locationLabel),
                                  if (!c.isVerified)
                                    Text('Sin verificar', style: TextStyle(fontSize: 12, color: Colors.orange.shade800)),
                                ],
                              ),
                              trailing: _trailingFor(c),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // Área de acción de ancho fijo: evita que la lista "salte" entre botón y chip.
  Widget _trailingFor(DiscoverableCommittee c) {
    final Widget child;
    if (c.isMember) {
      child = OutlinedButton(
        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
        onPressed: () => _unfollow(c),
        child: const Text('Siguiendo', maxLines: 1),
      );
    } else if (c.isPending) {
      child = OutlinedButton(
        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
        onPressed: () => _cancel(c),
        child: const Text('Cancelar', maxLines: 1),
      );
    } else {
      child = FilledButton(
        style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 12)),
        onPressed: () => _follow(c),
        child: const Text('Seguir', maxLines: 1),
      );
    }
    return SizedBox(width: 116, height: 40, child: Center(child: child));
  }
}
