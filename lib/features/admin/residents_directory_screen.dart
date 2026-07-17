import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/session_providers.dart';
import 'add_member_screen.dart';
import 'member_detail_screen.dart';

/// Directorio GLOBAL de residentes (Stitch v2): todos los inmuebles del
/// administrador en una sola lista, con buscador, chips de estado (Todos /
/// Deben / Al corriente) y filtro por inmueble. Cada residente lleva su
/// etiqueta de estado con monto (roja si debe, verde al corriente); tocarlo
/// abre su ficha (si es de otro inmueble, primero lo vuelve el activo).
class ResidentsDirectoryScreen extends ConsumerStatefulWidget {
  const ResidentsDirectoryScreen({super.key, this.initialDelinquent});

  /// Filtro de estado inicial: `true` = deben, `false` = al corriente,
  /// `null` = todos (para abrirla desde las tarjetas del inicio).
  final bool? initialDelinquent;

  @override
  ConsumerState<ResidentsDirectoryScreen> createState() => _ResidentsDirectoryScreenState();
}

class _ResidentsDirectoryScreenState extends ConsumerState<ResidentsDirectoryScreen> {
  String _query = '';
  String? _committeeId; // null = todos los inmuebles
  bool? _delinquent; // null = todos, true = deben, false = al corriente

  @override
  void initState() {
    super.initState();
    _delinquent = widget.initialDelinquent;
  }

  @override
  Widget build(BuildContext context) {
    final allAsync = ref.watch(allMyMembersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Residentes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AddMemberScreen()),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Agregar residente'),
      ),
      body: allAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar los residentes: $e')),
        data: (all) {
          // Los dados de baja no aparecen en el directorio.
          final active = all.where((e) => e.$1.status != MemberStatus.inactive).toList();
          final committees = <Committee>[];
          for (final (_, c, _) in active) {
            if (!committees.any((x) => x.id == c.id)) committees.add(c);
          }

          final q = _query.trim().toLowerCase();
          final filtered = active.where((e) {
            final (m, c, _) = e;
            if (_committeeId != null && c.id != _committeeId) return false;
            if (_delinquent == true && !m.isDelinquent) return false;
            if (_delinquent == false && !m.isUpToDate) return false;
            if (q.isNotEmpty &&
                !m.name.toLowerCase().contains(q) &&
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
                    hintText: 'Buscar residente...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              // Chips de estado + filtro por inmueble (solo si hay varios).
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
                    if (committees.length > 1) ...[
                      const SizedBox(width: 16),
                      for (final c in committees) ...[
                        ChoiceChip(
                          avatar: Icon(Icons.apartment,
                              size: 18,
                              color: _committeeId == c.id ? Colors.white : AppTheme.primary),
                          label: Text(c.name),
                          selected: _committeeId == c.id,
                          onSelected: (v) => setState(() => _committeeId = v ? c.id : null),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(allMyMembersProvider),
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
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _ResidentTile(
                            member: filtered[i].$1,
                            committee: filtered[i].$2,
                            roomName: filtered[i].$3,
                            onOpen: () => _open(filtered[i].$1, filtered[i].$2),
                          ),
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

  /// Abre la ficha del residente. Si pertenece a otro inmueble, primero lo
  /// vuelve el inmueble activo (la ficha lee del inmueble activo).
  Future<void> _open(Member member, Committee committee) async {
    final session = ref.read(sessionProvider.notifier);
    if (ref.read(activeCommitteeIdProvider) != committee.id) {
      await session.setActiveCommittee(committee.id);
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: member.id)),
    );
  }
}

/// Tarjeta del residente (Stitch v2): nombre grande, "inmueble · habitación"
/// y la etiqueta de estado con monto (color + texto, nunca solo color).
class _ResidentTile extends StatelessWidget {
  const _ResidentTile({
    required this.member,
    required this.committee,
    required this.onOpen,
    this.roomName,
  });
  final Member member;
  final Committee committee;
  final String? roomName;
  final VoidCallback onOpen;

  String get _initials {
    final parts = member.name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first[0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return '$first$second'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final debe = member.isDelinquent;
    final color = debe ? Colors.red.shade700 : Colors.green.shade700;
    final bg = debe ? Colors.red.shade50 : Colors.green.shade50;
    final pill = debe && member.debtTotal > 0
        ? 'Debe \$${member.debtTotal.toStringAsFixed(0)}'
        : debe
            ? member.debtLabel
            : 'Al corriente';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.primarySoft,
                child: Text(_initials,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(member.name,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        text: committee.name,
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 14),
                        children: [
                          if (roomName != null)
                            TextSpan(
                              text: ' · $roomName',
                              style: const TextStyle(
                                  color: AppTheme.primary, fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  pill,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
