import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Cuota y periodicidad del comité. Cambiar la cuota registra el cambio en el
/// historial (audit trail) para poder explicarlo en la asamblea.
class TariffScreen extends ConsumerWidget {
  const TariffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    final history = ref.watch(tariffHistoryProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Cuota y periodicidad')),
      body: committee == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  color: AppTheme.primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text('Cuota actual',
                            style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primary)),
                        const SizedBox(height: 8),
                        Text('\$${committee.tariffAmount.toStringAsFixed(0)}',
                            style: theme.textTheme.displaySmall?.copyWith(
                                color: AppTheme.primary, fontWeight: FontWeight.w800)),
                        Text('Cobro ${committee.billingFrequency.label.toLowerCase()}',
                            style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _changeTariff(context, ref),
                  icon: const Icon(Icons.edit),
                  label: const Text('Cambiar cuota'),
                ),
                const SizedBox(height: 24),
                Text('Historial de cambios', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                if (history.isEmpty)
                  Text('Aún no se ha cambiado la cuota.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
                else
                  for (final h in history)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.history),
                        title: Text('\$${h.oldAmount.toStringAsFixed(0)} → \$${h.newAmount.toStringAsFixed(0)}'),
                        subtitle: Text([
                          if (h.reason != null && h.reason!.isNotEmpty) h.reason!,
                          if (h.changedAt != null)
                            '${h.changedAt!.day}/${h.changedAt!.month}/${h.changedAt!.year}',
                        ].join(' · ')),
                      ),
                    ),
              ],
            ),
    );
  }

  Future<void> _changeTariff(BuildContext context, WidgetRef ref) async {
    final committee = ref.read(activeCommitteeProvider).valueOrNull;
    if (committee == null) return;
    final amountCtrl = TextEditingController(text: committee.tariffAmount.toStringAsFixed(0));
    final reasonCtrl = TextEditingController();
    var frequency = committee.billingFrequency;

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
              Text('Cambiar cuota', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Nueva cuota', prefixText: '\$ '),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<BillingFrequency>(
                initialValue: frequency,
                decoration: const InputDecoration(labelText: 'Periodicidad'),
                items: [
                  for (final f in BillingFrequency.values)
                    DropdownMenuItem(value: f, child: Text(f.label)),
                ],
                onChanged: (v) => setLocal(() => frequency = v ?? frequency),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar cambio')),
            ],
          ),
        ),
      ),
    );

    if (saved != true) return;
    final amount = double.tryParse(amountCtrl.text.trim());
    if (amount == null || amount <= 0) return;
    final user = ref.read(sessionProvider)!;
    await ref.read(committeeRepositoryProvider).changeTariff(
          committee: committee,
          newAmount: amount,
          frequency: frequency,
          byUserId: user.id,
          reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim(),
        );
    ref.invalidate(activeCommitteeProvider);
    ref.invalidate(tariffHistoryProvider);
  }
}
