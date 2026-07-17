import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/committee.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import 'create_committee_screen.dart';

/// "Mis inmuebles": el administrador lista sus inmuebles (1 admin : N inmuebles),
/// cambia el inmueble activo y crea otro (ya no solo en el onboarding). Ver
/// CLAUDE.md > Decisiones de producto y Fase 2.
class MyCommitteesScreen extends ConsumerWidget {
  const MyCommitteesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final committeesAsync = ref.watch(myCommitteesProvider);
    final activeId = ref.watch(activeCommitteeIdProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mis inmuebles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CreateCommitteeScreen()),
        ),
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('Nuevo inmueble'),
      ),
      body: committeesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No se pudieron cargar tus inmuebles: $e'),
          ),
        ),
        data: (committees) {
          if (committees.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.apartment, size: 56, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    const Text('Aún no tienes inmuebles. Crea el primero.', textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Text('Toca un inmueble para trabajar en él.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              for (final c in committees)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(Icons.apartment,
                        color: c.id == activeId ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant),
                    title: Row(
                      children: [
                        Flexible(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                        if (c.id == activeId) ...[
                          const SizedBox(width: 8),
                          Chip(
                            label: const Text('Activo'),
                            backgroundColor: AppTheme.primarySoft,
                            labelStyle: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                      ],
                    ),
                    subtitle: _location(c).isEmpty ? null : Text(_location(c)),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Opciones del inmueble',
                      onSelected: (v) {
                        if (v == 'work') {
                          _switchTo(context, ref, c);
                        } else if (v == 'delete') {
                          _deleteOrArchive(context, ref, c);
                        }
                      },
                      itemBuilder: (_) => [
                        if (c.id != activeId)
                          const PopupMenuItem(
                            value: 'work',
                            child: ListTile(leading: Icon(Icons.login), title: Text('Trabajar aquí')),
                          ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Eliminar inmueble')),
                        ),
                      ],
                    ),
                    onTap: c.id == activeId ? null : () => _switchTo(context, ref, c),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _location(Committee c) => [c.locality, c.municipality, c.state]
      .where((e) => e != null && e.isNotEmpty)
      .join(', ');

  Future<void> _switchTo(BuildContext context, WidgetRef ref, Committee c) async {
    await ref.read(sessionProvider.notifier).setActiveCommittee(c.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ahora trabajas en ${c.name}')),
    );
    Navigator.of(context).pop();
  }

  /// Elimina un inmueble: si tiene residentes o pagos registrados, lo ARCHIVA
  /// (baja lógica, conserva historial); si está vacío, lo borra por completo.
  /// Ver CLAUDE.md > Decisiones de producto (eliminar inmueble).
  Future<void> _deleteOrArchive(BuildContext context, WidgetRef ref, Committee c) async {
    // ¿Tiene datos? Basta con residentes o pagos para no romper el audit trail.
    final members = await ref.read(memberRepositoryProvider).byCommittee(c.id);
    final payments = await ref.read(paymentRepositoryProvider).byCommittee(c.id);
    final hasData = members.isNotEmpty || payments.isNotEmpty;
    if (!context.mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(hasData ? 'Archivar inmueble' : 'Eliminar inmueble'),
        content: Text(hasData
            ? 'El inmueble "${c.name}" tiene residentes o pagos registrados, así que se '
                'archivará: dejará de aparecer en tu lista pero se conserva todo su historial.'
            : 'Se eliminará por completo el inmueble "${c.name}". Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(hasData ? 'Archivar' : 'Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final repo = ref.read(committeeRepositoryProvider);
      if (hasData) {
        await repo.archive(c.id);
      } else {
        await repo.delete(c.id);
      }
      ref.invalidate(myCommitteesProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(hasData ? 'Inmueble archivado' : 'Inmueble eliminado')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar: $e')),
      );
    }
  }
}
