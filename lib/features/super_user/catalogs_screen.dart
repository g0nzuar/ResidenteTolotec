import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icon_names.dart';
import '../../core/ids.dart';
import '../../models/catalog_entry.dart';
import '../../models/failure_type.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Administrar catálogos globales (Superadmin): formas de pago, categorías de
/// gasto y tipos de desperfecto. En los dos primeros "eliminar" es desactivar
/// (`isActive=false`) — nunca se borra de verdad, para no romper el historial
/// de pagos/gastos que ya usan ese `code` (migración 069). Los tipos de
/// desperfecto sí se borran de verdad: son solo sugerencias de texto, sin FK
/// que dependa de ellos (migración 070).
class CatalogsScreen extends StatefulWidget {
  const CatalogsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<CatalogsScreen> createState() => _CatalogsScreenState();
}

enum _CatalogSection { paymentMethods, expenseCategories, failureTypes }

class _CatalogsScreenState extends State<CatalogsScreen> {
  _CatalogSection _section = _CatalogSection.paymentMethods;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('Administrar catálogos')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<_CatalogSection>(
                segments: const [
                  ButtonSegment(
                      value: _CatalogSection.paymentMethods,
                      label: Text('Formas de pago'),
                      icon: Icon(Icons.payments_outlined)),
                  ButtonSegment(
                      value: _CatalogSection.expenseCategories,
                      label: Text('Categorías de gasto'),
                      icon: Icon(Icons.receipt_long_outlined)),
                  ButtonSegment(
                      value: _CatalogSection.failureTypes,
                      label: Text('Desperfectos'),
                      icon: Icon(Icons.build_outlined)),
                ],
                selected: {_section},
                onSelectionChanged: (s) => setState(() => _section = s.first),
              ),
            ),
          ),
          Expanded(
            child: switch (_section) {
              _CatalogSection.paymentMethods => const _CatalogList(kind: _CatalogKind.paymentMethod),
              _CatalogSection.expenseCategories => const _CatalogList(kind: _CatalogKind.expenseCategory),
              _CatalogSection.failureTypes => const _FailureTypesList(),
            },
          ),
        ],
      ),
    );
  }
}

enum _CatalogKind { paymentMethod, expenseCategory }

class _CatalogList extends ConsumerWidget {
  const _CatalogList({required this.kind});
  final _CatalogKind kind;

  bool get _isPayment => kind == _CatalogKind.paymentMethod;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entriesAsync = _isPayment ? ref.watch(paymentMethodsProvider) : ref.watch(expenseCategoriesProvider);

    return entriesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
      data: (entries) {
        final sorted = [...entries]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _editEntry(context, ref, null, nextSortOrder: sorted.length),
            icon: const Icon(Icons.add),
            label: Text(_isPayment ? 'Nueva forma de pago' : 'Nueva categoría'),
          ),
          body: sorted.isEmpty
              ? Center(
                  child: Text('Sin entradas todavía.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final e = sorted[i];
                    return Card(
                      child: ListTile(
                        leading: _isPayment
                            ? const Icon(Icons.payments_outlined)
                            : Icon(iconForExpenseCategory(e.icon)),
                        title: Text(e.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: e.isActive ? null : theme.colorScheme.onSurfaceVariant,
                              decoration: e.isActive ? null : TextDecoration.lineThrough,
                            )),
                        subtitle: Text(e.isActive ? 'Activa' : 'Desactivada — no se ofrece en nuevos registros'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: e.isActive,
                              onChanged: (v) => _save(context, ref, e.copyWith(isActive: v)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Editar',
                              onPressed: () => _editEntry(context, ref, e),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _save(BuildContext context, WidgetRef ref, CatalogEntry entry) async {
    final repo = ref.read(catalogRepositoryProvider);
    if (_isPayment) {
      await repo.upsertPaymentMethod(entry);
      if (!context.mounted) return;
      ref.invalidate(paymentMethodsProvider);
    } else {
      await repo.upsertExpenseCategory(entry);
      if (!context.mounted) return;
      ref.invalidate(expenseCategoriesProvider);
    }
  }

  Future<void> _editEntry(BuildContext context, WidgetRef ref, CatalogEntry? existing, {int nextSortOrder = 0}) async {
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    var icon = existing?.icon ?? (kExpenseCategoryIcons.keys.first);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setLocal) => AlertDialog(
          title: Text(existing == null
              ? (_isPayment ? 'Nueva forma de pago' : 'Nueva categoría de gasto')
              : 'Editar "${existing.label}"'),
          // SingleChildScrollView: cuando aparece el teclado, el contenido se
          // desplaza en vez de desbordar el diálogo (overflow).
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: labelCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nombre visible'),
                ),
                if (!_isPayment) ...[
                  const SizedBox(height: 16),
                  const Text('Ícono'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in kExpenseCategoryIcons.entries)
                        ChoiceChip(
                          avatar: Icon(entry.value, size: 18),
                          label: const SizedBox.shrink(),
                          selected: icon == entry.key,
                          onSelected: (_) => setLocal(() => icon = entry.key),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Guardar')),
          ],
        ),
      ),
    );

    // El diálogo cierra con animación: el widget que abrió `_editEntry` puede
    // haberse desmontado para cuando termina el `await` (ej. si el usuario
    // navegó mientras tanto). Sin este guard, usar `ref` después revienta con
    // "Failed assertion" (WidgetRef usado tras desmontar el widget).
    if (!context.mounted) {
      labelCtrl.dispose();
      return;
    }
    final label = labelCtrl.text.trim();
    labelCtrl.dispose();
    if (saved != true || label.isEmpty) return;

    final entry = CatalogEntry(
      code: existing?.code ?? _slugify(label),
      label: label,
      icon: _isPayment ? null : icon,
      sortOrder: existing?.sortOrder ?? nextSortOrder,
      isActive: existing?.isActive ?? true,
    );
    await _save(context, ref, entry);
  }

  /// Genera un `code` estable a partir del nombre (minúsculas, sin acentos ni
  /// espacios). Se usa solo al CREAR: el `code` de una entrada existente nunca
  /// cambia (es la llave que referencian pagos/gastos históricos).
  String _slugify(String label) {
    const accents = 'áéíóúüñÁÉÍÓÚÜÑ';
    const plain = 'aeiouunAEIOUUN';
    var s = label.toLowerCase();
    for (var i = 0; i < accents.length; i++) {
      s = s.replaceAll(accents[i], plain[i].toLowerCase());
    }
    s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    return s.isEmpty ? 'entry_${DateTime.now().millisecondsSinceEpoch}' : s;
  }
}

/// Tipos de desperfecto: sin `code` estable ni FK, así que sí se pueden
/// borrar de verdad (a diferencia de las formas de pago/categorías de gasto).
class _FailureTypesList extends ConsumerWidget {
  const _FailureTypesList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final typesAsync = ref.watch(failureTypesProvider);

    return typesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
      data: (types) {
        final sorted = [...types]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _add(context, ref, nextSortOrder: sorted.length),
            icon: const Icon(Icons.add),
            label: const Text('Nuevo tipo'),
          ),
          body: sorted.isEmpty
              ? Center(
                  child: Text('Sin entradas todavía.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final t = sorted[i];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.build_outlined),
                        title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Eliminar',
                          onPressed: () => _delete(context, ref, t),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, {required int nextSortOrder}) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Nuevo tipo de desperfecto'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Ruido excesivo'),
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
    if (!context.mounted) {
      ctrl.dispose();
      return;
    }
    ctrl.dispose();
    if (name == null) return;
    await ref.read(failureTypeRepositoryProvider).add(FailureType(id: newId(), name: name, sortOrder: nextSortOrder));
    if (!context.mounted) return;
    ref.invalidate(failureTypesProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, FailureType type) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Eliminar tipo de desperfecto'),
        content: Text('Se eliminará "${type.name}" de las sugerencias. No afecta reportes ya enviados.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ref.read(failureTypeRepositoryProvider).delete(type.id);
    if (!context.mounted) return;
    ref.invalidate(failureTypesProvider);
  }
}
