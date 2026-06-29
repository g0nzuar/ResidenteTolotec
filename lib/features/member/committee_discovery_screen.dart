import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/mexico.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/verification.dart';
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

  Future<void> _follow(DiscoverableCommittee c) async {
    final user = ref.read(sessionProvider);
    try {
      await ref.read(authRepositoryProvider).requestToJoin(committeeId: c.id, name: user?.name);
      ref.invalidate(discoverCommitteesProvider((state: _state, search: _search)));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solicitud enviada. El tesorero la revisará.')),
      );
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

  Widget _trailingFor(DiscoverableCommittee c) {
    if (c.isMember) return const VerifiedChip(label: 'Miembro');
    if (c.isPending) return const PendingChip(label: 'En revisión');
    return FilledButton(
      onPressed: () => _follow(c),
      child: const Text('Seguir'),
    );
  }
}
