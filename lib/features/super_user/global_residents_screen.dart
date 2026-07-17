import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import 'super_committee_screen.dart';

/// Directorio GLOBAL de residentes (super usuario): todos los de todos los
/// inmuebles del sistema, con buscador y filtro de estado. Solo lectura: tocar
/// uno abre el inmueble al que pertenece (`SuperCommitteeScreen`), no una
/// ficha de edición individual — eso sigue siendo trabajo del administrador
/// dueño. [embedded] oculta su propio AppBar cuando vive dentro de
/// `GlobalScreen`.
class GlobalResidentsScreen extends ConsumerStatefulWidget {
  const GlobalResidentsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  ConsumerState<GlobalResidentsScreen> createState() => _GlobalResidentsScreenState();
}

class _GlobalResidentsScreenState extends ConsumerState<GlobalResidentsScreen> {
  String _query = '';
  bool? _delinquent; // null = todos, true = deben, false = al corriente

  @override
  Widget build(BuildContext context) {
    final allAsync = ref.watch(allMembersGlobalProvider);

    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('Residentes')),
      body: allAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar los residentes: $e')),
        data: (all) {
          final active = all.where((e) => e.$1.status != MemberStatus.inactive).toList();
          final q = _query.trim().toLowerCase();
          final filtered = active.where((e) {
            final (m, c, _) = e;
            if (_delinquent == true && !m.isDelinquent) return false;
            if (_delinquent == false && !m.isUpToDate) return false;
            if (q.isNotEmpty &&
                !m.name.toLowerCase().contains(q) &&
                !c.name.toLowerCase().contains(q) &&
                m.serviceNumber.toString() != q) {
              return false;
            }
            return true;
          }).toList()
            ..sort((a, b) => a.$1.name.compareTo(b.$1.name));

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Buscar residente o inmueble...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _stateChip('Todos', null),
                    const SizedBox(width: 8),
                    _stateChip('Deben', true),
                    const SizedBox(width: 8),
                    _stateChip('Al corriente', false),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(allMembersGlobalProvider),
                  child: filtered.isEmpty
                      ? ListView(children: [
                          const SizedBox(height: 140),
                          Center(
                            child: Text('No hay residentes con esos filtros.',
                                style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                          ),
                        ])
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final (m, c, roomName) = filtered[i];
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: m.isDelinquent ? Colors.red.shade50 : Colors.green.shade50,
                                  child: Icon(Icons.person,
                                      color: m.isDelinquent ? Colors.red.shade700 : Colors.green.shade700),
                                ),
                                title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text([
                                  c.name,
                                  ?roomName,
                                ].join(' · ')),
                                trailing: Text(
                                  m.debtLabel,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: m.isDelinquent ? Colors.red.shade700 : Colors.green.shade700,
                                  ),
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => SuperCommitteeScreen(committee: c)),
                                ),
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

  Widget _stateChip(String label, bool? value) {
    final selected = _delinquent == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _delinquent = value),
    );
  }
}
