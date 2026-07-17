import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icon_names.dart';
import '../../models/catalog_entry.dart';
import '../../models/expense.dart';
import '../../providers/data_providers.dart';
import 'view_models/expenses_view_model.dart';

/// Gastos del comité: registrar y ver historial (cloro, luz, fontanero…).
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gastos del inmueble')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Registrar gasto'),
      ),
      body: expensesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar los gastos: $e')),
        data: (gastos) {
          final total = gastos.fold<double>(0, (s, e) => s + e.amount);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Card(
                  child: ListTile(
                    title: const Text('Total de gastos'),
                    trailing: Text('\$${total.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              Expanded(
                child: gastos.isEmpty
                    ? Center(child: Text('Sin gastos registrados.', style: TextStyle(color: Colors.grey[600])))
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: gastos.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _ExpenseTile(gastos[i]),
                      ),
              ),
              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final categories = (ref.read(expenseCategoriesProvider).valueOrNull ?? const <CatalogEntry>[])
        .where((c) => c.isActive)
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (categories.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No hay categorías de gasto activas.')));
      }
      return;
    }
    var category = categories.first.code;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Registrar gasto', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Tipo de gasto'),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c.code, child: Text(c.label)),
                ],
                onChanged: (v) => setLocal(() => category = v ?? category),
              ),
              const SizedBox(height: 12),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ '),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar gasto')),
            ],
          ),
        ),
      ),
    );

    if (saved != true) return;
    await ref.read(addExpenseProvider).call(
          category: category,
          description: descCtrl.text,
          rawAmount: amountCtrl.text,
        );
  }
}

class _ExpenseTile extends ConsumerWidget {
  const _ExpenseTile(this.e);
  final Expense e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(expenseCategoriesProvider).valueOrNull ?? const <CatalogEntry>[];
    final match = categories.where((c) => c.code == e.category).firstOrNull;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: Icon(iconForExpenseCategory(match?.icon), color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        title: Text(e.description, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(match?.label ?? e.category),
        trailing: Text('\$${e.amount.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
