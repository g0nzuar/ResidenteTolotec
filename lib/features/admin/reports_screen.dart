import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pdf/pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../../providers/session_providers.dart';
import 'expenses_screen.dart';

/// Reporte para la asamblea: ingresos, gastos, saldo y morosos, con accesos a
/// gastos y exportación. Stitch: reportes.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final payments = ref.watch(committeePaymentsProvider).valueOrNull ?? const [];
    final expenses = ref.watch(expensesProvider).valueOrNull ?? const [];
    final members = ref.watch(membersProvider).valueOrNull ?? const [];

    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    final ingresos = payments.fold<double>(0, (s, p) => s + p.amount);
    final gastos = expenses.fold<double>(0, (s, e) => s + e.amount);
    final saldo = ingresos - gastos;
    final morosos = members.where((m) => m.isDelinquent).length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Reporte para la asamblea', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('Resumen del periodo actual',
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 20),
        Card(
          color: AppTheme.primary,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Saldo disponible', style: TextStyle(color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 4),
                Text('\$${saldo.toStringAsFixed(0)}',
                    style: theme.textTheme.displaySmall?.copyWith(color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Row(label: 'Ingresos (pagos)', value: '\$${ingresos.toStringAsFixed(0)}', color: Colors.green.shade700),
        _Row(label: 'Gastos del comité', value: '- \$${gastos.toStringAsFixed(0)}', color: Colors.red.shade700),
        _Row(label: 'Vecinos morosos', value: '$morosos'),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ExpensesScreen()),
          ),
          icon: const Icon(Icons.account_balance_wallet_outlined),
          label: const Text('Gastos del comité'),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            final bytes = await PdfService.buildReport(
              committeeName: committee?.name ?? 'Comité de agua',
              periodLabel: 'Periodo actual',
              ingresos: ingresos,
              gastos: gastos,
              morosos: morosos,
              totalVecinos: members.length,
              expenses: expenses,
            );
            await PdfService.share(bytes, filename: 'reporte-asamblea.pdf');
          },
          icon: const Icon(Icons.download),
          label: const Text('Descargar reporte (PDF)'),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(label),
        trailing: Text(value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color)),
      ),
    );
  }
}
