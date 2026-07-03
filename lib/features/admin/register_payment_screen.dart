import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../providers/session_providers.dart';
import 'receipt_screen.dart';
import 'view_models/register_payment_view_model.dart';

/// Registrar pago (Stitch: "registrar_pago"). Monto prellenado con la tarifa,
/// forma de pago, comentarios y confirmar → genera el recibo.
class RegisterPaymentScreen extends ConsumerStatefulWidget {
  const RegisterPaymentScreen({super.key, required this.member});
  final Member member;

  @override
  ConsumerState<RegisterPaymentScreen> createState() => _RegisterPaymentScreenState();
}

class _RegisterPaymentScreenState extends ConsumerState<RegisterPaymentScreen> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final vm = ref.read(registerPaymentViewModelProvider.notifier);
    final amount = ref.read(registerPaymentViewModelProvider).amount;
    try {
      final receipt = await vm.submit(
        member: widget.member,
        details: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ReceiptScreen(receipt: receipt, member: widget.member, amount: amount),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo registrar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(registerPaymentViewModelProvider);
    final vm = ref.read(registerPaymentViewModelProvider.notifier);
    final amount = state.amount;
    final method = state.method;
    final saving = state.submitting;
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    final periodLabel = committee?.billingFrequency.label ?? 'Cuota';

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar pago')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(widget.member.name, style: theme.textTheme.titleLarge),
          Text('Toma #${widget.member.serviceNumber}',
              style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 20),

          // Tarjeta de monto.
          Card(
            color: AppTheme.primarySoft,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  Text('Monto a pagar',
                      style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primary)),
                  const SizedBox(height: 8),
                  Text('\$${amount.toStringAsFixed(0)}',
                      style: theme.textTheme.displaySmall?.copyWith(
                          color: AppTheme.primary, fontWeight: FontWeight.w800, fontSize: 40)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                    child: Text('Cuota ${periodLabel.toLowerCase()}',
                        style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
                  ),
                  TextButton(
                    onPressed: _editAmount,
                    child: const Text('Cambiar monto'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          Text('Forma de pago', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _MethodCard(
                icon: Icons.payments_outlined,
                label: 'Efectivo',
                selected: method == PaymentMethod.cash,
                onTap: () => vm.setMethod(PaymentMethod.cash),
              )),
              const SizedBox(width: 12),
              Expanded(child: _MethodCard(
                icon: Icons.account_balance_outlined,
                label: 'Transferencia',
                selected: method == PaymentMethod.transfer,
                onTap: () => vm.setMethod(PaymentMethod.transfer),
              )),
            ],
          ),
          const SizedBox(height: 20),

          Text('Comentarios (opcional)', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Añade notas sobre el pago...'),
          ),
          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed: saving ? null : _confirm,
            icon: saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_circle_outline),
            label: Text(saving ? 'Guardando...' : 'Confirmar pago'),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar y volver'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editAmount() async {
    final current = ref.read(registerPaymentViewModelProvider).amount;
    final controller = TextEditingController(text: current.toStringAsFixed(0));
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Monto del pago'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\$ '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(controller.text.trim())),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (result != null && result > 0) {
      ref.read(registerPaymentViewModelProvider.notifier).setAmount(result);
    }
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.primary : Theme.of(context).colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 28, color: selected ? AppTheme.primary : null),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
