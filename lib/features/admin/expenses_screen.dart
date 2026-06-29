import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../models/enums.dart';
import '../../models/expense.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Gastos del comité: registrar y ver historial (cloro, luz, fontanero…).
class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Gastos del comité')),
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
    var category = ExpenseCategory.electricity;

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
              DropdownButtonFormField<ExpenseCategory>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Tipo de gasto'),
                items: [
                  for (final c in ExpenseCategory.values)
                    DropdownMenuItem(value: c, child: Text(c.label)),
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
    final amount = double.tryParse(amountCtrl.text.trim());
    if (amount == null || amount <= 0 || descCtrl.text.trim().isEmpty) return;
    final user = ref.read(sessionProvider)!;
    final committeeId = ref.read(activeCommitteeIdProvider)!;
    await ref.read(expenseRepositoryProvider).add(Expense(
          id: newId(),
          committeeId: committeeId,
          category: category,
          description: descCtrl.text.trim(),
          amount: amount,
          expenseDate: DateTime.now(),
          registeredById: user.id,
        ));
    ref.invalidate(expensesProvider);
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile(this.e);
  final Expense e;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: Icon(e.category.icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        title: Text(e.description, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(e.category.label),
        trailing: Text('\$${e.amount.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }
}
