import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../models/expense.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../providers/data_providers.dart';
import 'expenses_screen.dart';

/// Pagos y gastos del inmueble activo en una sola lista, del más reciente al
/// más antiguo: lo que entró (verde) y lo que salió (rojo), con acceso a
/// registrar gastos.
class PaymentsExpensesScreen extends ConsumerWidget {
  const PaymentsExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final paymentsAsync = ref.watch(committeePaymentsProvider);
    final expensesAsync = ref.watch(expensesProvider);
    final members = ref.watch(membersProvider).valueOrNull ?? const <Member>[];
    final memberNames = {for (final m in members) m.id: m.name};
    final categoryLabels = {
      for (final c in ref.watch(expenseCategoriesProvider).valueOrNull ?? const []) c.code: c.label,
    };

    final loading = paymentsAsync.isLoading || expensesAsync.isLoading;
    final payments = paymentsAsync.valueOrNull ?? const <Payment>[];
    final expenses = expensesAsync.valueOrNull ?? const <Expense>[];

    // Mezcla ambos orígenes ordenados por fecha, lo más nuevo primero.
    final moves = <_Move>[
      for (final p in payments)
        _Move(
          date: p.paymentDate,
          amount: p.amount,
          isIncome: true,
          title: memberNames[p.memberId] ?? 'Residente',
          detail: p.concept ?? (p.isOneOff ? 'Pago único' : 'Renta'),
        ),
      for (final e in expenses)
        _Move(
          date: e.expenseDate,
          amount: e.amount,
          isIncome: false,
          title: e.description,
          detail: categoryLabels[e.category] ?? e.category,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));

    final entradas = payments.fold<double>(0, (s, p) => s + p.amount);
    final salidas = expenses.fold<double>(0, (s, e) => s + e.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Pagos y gastos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ExpensesScreen()),
        ),
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('Ver gastos'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(committeePaymentsProvider);
          ref.invalidate(expensesProvider);
        },
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  // Resumen de arriba: entró / salió / queda.
                  Row(
                    children: [
                      Expanded(
                          child: _SummaryChip(
                              label: 'Entró', amount: entradas, color: Colors.green.shade700)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _SummaryChip(
                              label: 'Salió', amount: salidas, color: Colors.red.shade700)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _SummaryChip(
                              label: 'Queda',
                              amount: entradas - salidas,
                              color: theme.colorScheme.primary)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (moves.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 120),
                      child: Center(
                        child: Text('Aún no hay pagos ni gastos en este inmueble.',
                            style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                      ),
                    )
                  else
                    for (final m in moves) _MoveTile(m),
                ],
              ),
      ),
    );
  }
}

class _Move {
  const _Move({
    required this.date,
    required this.amount,
    required this.isIncome,
    required this.title,
    required this.detail,
  });
  final DateTime date;
  final double amount;
  final bool isIncome;
  final String title;
  final String detail;
}

class _MoveTile extends StatelessWidget {
  const _MoveTile(this.m);
  final _Move m;

  @override
  Widget build(BuildContext context) {
    final color = m.isIncome ? Colors.green.shade700 : Colors.red.shade700;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: m.isIncome ? Colors.green.shade50 : Colors.red.shade50,
          child: Icon(m.isIncome ? Icons.south_west : Icons.north_east, color: color),
        ),
        title: Text(m.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${m.detail} · ${formatDate(m.date)}'),
        trailing: Text(
          '${m.isIncome ? '+' : '−'}\$${m.amount.toStringAsFixed(0)}',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color),
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.label, required this.amount, required this.color});
  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            FittedBox(
              child: Text('\$${amount.toStringAsFixed(0)}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
