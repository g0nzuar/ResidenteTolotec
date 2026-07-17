import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../models/room.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Catálogo de HABITACIONES/unidades del inmueble activo (rentas). El
/// administrador crea la lista y luego asigna una a cada residente desde la
/// ficha. Muestra cuáles están ocupadas (por un residente activo).
class RoomsScreen extends ConsumerWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final roomsAsync = ref.watch(roomsProvider);
    final members = ref.watch(membersProvider).valueOrNull ?? const <Member>[];
    // Ocupación: una habitación está ocupada si algún residente ACTIVO la tiene.
    final occupiedBy = <String, String>{
      for (final m in members)
        if (m.roomId != null && m.status == MemberStatus.active) m.roomId!: m.name,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Habitaciones')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addRoom(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Agregar habitación'),
      ),
      body: roomsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('No se pudieron cargar: $e'))),
        data: (rooms) {
          if (rooms.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.meeting_room_outlined, size: 56, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    const Text(
                      'Aún no hay habitaciones. Agrega las unidades de este inmueble '
                      '(ej. "Depto 1A", "Cuarto 3") para asignarlas a tus residentes.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: rooms.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final r = rooms[i];
              final who = occupiedBy[r.id];
              return Card(
                child: ListTile(
                  leading: Icon(Icons.meeting_room_outlined,
                      color: who != null ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant),
                  title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(who != null ? 'Ocupada · $who' : 'Libre'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Eliminar habitación',
                    onPressed: () => _deleteRoom(context, ref, r, who),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _addRoom(BuildContext context, WidgetRef ref) async {
    final committeeId = ref.read(activeCommitteeIdProvider);
    if (committeeId == null) return;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Nueva habitación'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Depto 1A, Cuarto 3'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isEmpty) return;
              Navigator.of(dialogCtx).pop(t);
            },
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null) return;
    try {
      await ref.read(roomRepositoryProvider).add(Room(id: newId(), committeeId: committeeId, name: name));
      ref.invalidate(roomsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Habitación agregada')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo agregar: $e')));
      }
    }
  }

  Future<void> _deleteRoom(BuildContext context, WidgetRef ref, Room room, String? occupiedBy) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Eliminar habitación'),
        content: Text(occupiedBy == null
            ? 'Se eliminará "${room.name}".'
            : 'La habitación "${room.name}" está asignada a $occupiedBy. Al eliminarla, esa persona quedará sin habitación.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(roomRepositoryProvider).delete(room.id);
      ref.invalidate(roomsProvider);
      ref.invalidate(membersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Habitación eliminada')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $e')));
      }
    }
  }
}
