import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/join_request.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Solicitudes de vecinos para unirse al comité (las decide el tesorero/vocal).
class JoinRequestsScreen extends ConsumerWidget {
  const JoinRequestsScreen({super.key});

  Future<void> _decide(BuildContext context, WidgetRef ref, JoinRequest r, bool approved) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    try {
      await ref.read(authRepositoryProvider).decideJoinRequest(
            requestId: r.id,
            approved: approved,
            byUserId: user.id,
          );
      ref.invalidate(pendingJoinRequestsProvider);
      ref.invalidate(membersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(approved ? 'Residente agregado al inmueble' : 'Solicitud rechazada')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reqAsync = ref.watch(pendingJoinRequestsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Solicitudes para unirse')),
      body: reqAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
        data: (requests) => requests.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('No hay solicitudes pendientes.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(pendingJoinRequestsProvider),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: requests.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final r = requests[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: AppTheme.primarySoft,
                                  child: Icon(Icons.person_add_alt, color: AppTheme.primary),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(r.requesterName ?? 'Residente',
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                      if (r.createdAt != null)
                                        Text('Solicitó el ${formatDateTime(r.createdAt)}',
                                            style: TextStyle(fontSize: 12.5, color: Colors.grey[600])),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(backgroundColor: Colors.green.shade600),
                                    onPressed: () => _decide(context, ref, r, true),
                                    icon: const Icon(Icons.check),
                                    label: const Text('Aceptar'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _decide(context, ref, r, false),
                                    icon: const Icon(Icons.close),
                                    label: const Text('Rechazar'),
                                  ),
                                ),
                              ],
                            ),
                          ],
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

/// Botón de barra con contador de solicitudes pendientes (tesorero/vocal).
class JoinRequestsBadgeButton extends ConsumerWidget {
  const JoinRequestsBadgeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingJoinRequestsCountProvider);
    return IconButton(
      tooltip: 'Solicitudes para unirse',
      icon: Badge(
        isLabelVisible: pending > 0,
        label: Text('$pending'),
        child: const Icon(Icons.person_add_alt_outlined),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const JoinRequestsScreen()),
      ),
    );
  }
}
