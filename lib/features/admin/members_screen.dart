import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import 'add_member_screen.dart';
import 'member_detail_screen.dart';

/// Lista de vecinos clasificada en PAGADOS | MOROSOS, con búsqueda por nombre o
/// número de toma y etiqueta de periodos vencidos. Es la vista de "quién debe".
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  bool _showDelinquent = true; // arranca en MOROSOS: lo primero que importa.
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addMember,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Agregar vecino'),
      ),
      body: membersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudieron cargar los vecinos: $e')),
      data: (allMembers) {
        // Los archivados (inactivos) no aparecen en las listas activas.
        final members = allMembers.where((m) => m.status != MemberStatus.inactive).toList();
        final q = _query.trim().toLowerCase();
        final filtered = members.where((m) {
          final matchesTab = _showDelinquent ? m.isDelinquent : m.isUpToDate;
          final matchesQuery = q.isEmpty ||
              m.name.toLowerCase().contains(q) ||
              m.serviceNumber.toString() == q;
          return matchesTab && matchesQuery;
        }).toList();

        final delinquentCount = members.where((m) => m.isDelinquent).length;
        final paidCount = members.length - delinquentCount;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre o número de toma',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text('Deben ($delinquentCount)'), icon: const Icon(Icons.warning_amber)),
                  ButtonSegment(value: false, label: Text('Al corriente ($paidCount)'), icon: const Icon(Icons.check_circle)),
                ],
                selected: {_showDelinquent},
                onSelectionChanged: (s) => setState(() => _showDelinquent = s.first),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(membersProvider),
                child: filtered.isEmpty
                    ? ListView(children: [
                        const SizedBox(height: 160),
                        Center(
                          child: Text(
                            _showDelinquent ? 'Nadie debe. ¡Buen trabajo!' : 'Sin vecinos al corriente.',
                            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                          ),
                        ),
                      ])
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) => _MemberTile(member: filtered[i]),
                      ),
              ),
            ),
          ],
        );
      },
    ),
    );
  }

  void _addMember() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AddMemberScreen()),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) {
    final delinquent = member.isDelinquent;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primarySoft,
          child: Text('${member.serviceNumber}',
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary)),
        ),
        title: Text(member.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        subtitle: Text(
          member.debtLabel,
          style: TextStyle(
            fontSize: 15,
            color: delinquent ? Colors.red[700] : Colors.green[700],
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: member.id)),
        ),
      ),
    );
  }
}
