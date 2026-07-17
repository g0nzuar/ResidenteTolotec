import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/verification.dart';
import '../../providers/data_providers.dart';
import 'super_committee_screen.dart';

/// Listado GLOBAL de inmuebles (super usuario): todos los del sistema, con
/// cuántos administradores (siempre 1, el dueño), auxiliares y residentes
/// tiene cada uno. [embedded] oculta su propio AppBar cuando vive dentro de
/// `GlobalScreen`.
class GlobalCommitteesScreen extends ConsumerWidget {
  const GlobalCommitteesScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final committeesAsync = ref.watch(allCommitteesProvider);
    final residentCounts = ref.watch(memberCountsProvider).valueOrNull ?? const {};
    final staffCounts = ref.watch(staffCountsProvider).valueOrNull ?? const {};
    return Scaffold(
      appBar: embedded ? null : AppBar(title: const Text('Inmuebles')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(allCommitteesProvider);
          ref.invalidate(memberCountsProvider);
          ref.invalidate(staffCountsProvider);
        },
        child: committeesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
          data: (committees) => committees.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 160),
                  Center(child: Text('Sin inmuebles.', style: TextStyle(color: Colors.grey[600]))),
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
                        isThreeLine: true,
                        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text([
                          if (c.location != null && c.location!.isNotEmpty) c.location!,
                          '1 admin · ${staffCounts[c.id] ?? 0} auxiliar(es) · ${residentCounts[c.id] ?? 0} residente(s)',
                        ].join('\n')),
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
