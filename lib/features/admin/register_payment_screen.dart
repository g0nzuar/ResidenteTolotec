import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/committee_vocab.dart';
import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/session_providers.dart';
import 'payment_success_screen.dart';
import 'view_models/register_payment_view_model.dart';

/// Valor del dropdown de frecuencia que representa "Pago único".
const _oneOffValue = 'one_off';

/// Ícono por `code` conocido; genérico para formas de pago nuevas que el
/// Superadmin agregue (el catálogo de formas de pago no guarda ícono propio).
IconData _methodIcon(String code) => switch (code) {
      'cash' => Icons.payments_outlined,
      'transfer' => Icons.account_balance_outlined,
      'check' => Icons.receipt_long_outlined,
      _ => Icons.payment_outlined,
    };

/// Registrar pago (Stitch v2): monto gigante editable, frecuencia como campo
/// desplegable (incluye "Pago único"), concepto libre, forma de pago,
/// comentarios y confirmar → pantalla de éxito con el recibo.
class RegisterPaymentScreen extends ConsumerStatefulWidget {
  const RegisterPaymentScreen({super.key, required this.member});
  final Member member;

  @override
  ConsumerState<RegisterPaymentScreen> createState() => _RegisterPaymentScreenState();
}

class _RegisterPaymentScreenState extends ConsumerState<RegisterPaymentScreen> {
  late final TextEditingController _amount;
  final _concept = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = ref.read(registerPaymentViewModelProvider(widget.member)).amount;
    _amount = TextEditingController(text: initial == 0 ? '' : initial.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _amount.dispose();
    _concept.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final vm = ref.read(registerPaymentViewModelProvider(widget.member).notifier);
    final amount = ref.read(registerPaymentViewModelProvider(widget.member)).amount;
    if (amount <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Escribe el monto del pago.')));
      return;
    }
    final vocab = CommitteeVocab.forKind(
        ref.read(activeCommitteeProvider).valueOrNull?.propertyKind ?? PropertyKind.rental);
    final concept = _concept.text.trim().isEmpty ? vocab.fee : _concept.text.trim();
    try {
      final receipt = await vm.submit(
        member: widget.member,
        concept: concept,
        details: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PaymentSuccessScreen(
            receipt: receipt,
            member: widget.member,
            amount: amount,
          ),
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
    final state = ref.watch(registerPaymentViewModelProvider(widget.member));
    final vm = ref.read(registerPaymentViewModelProvider(widget.member).notifier);
    final method = state.method;
    final saving = state.submitting;
    final freqValue = state.oneOff ? _oneOffValue : state.frequency.value;
    final vocab = CommitteeVocab.forKind(ref.watch(activeCommitteeProvider).valueOrNull?.propertyKind ?? PropertyKind.rental);

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar pago')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(widget.member.name, style: theme.textTheme.titleLarge),
          Text('Residente #${widget.member.serviceNumber}',
              style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),

          // Monto gigante editable en línea (Stitch v2).
          Center(
            child: Text('MONTO DEL PAGO',
                style: theme.textTheme.labelLarge?.copyWith(
                  letterSpacing: 1.2,
                  color: theme.colorScheme.onSurfaceVariant,
                )),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text('\$',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: AppTheme.primary)),
              const SizedBox(width: 8),
              IntrinsicWidth(
                child: TextField(
                  controller: _amount,
                  autofocus: false,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 44, fontWeight: FontWeight.w800, color: AppTheme.primary),
                  decoration: const InputDecoration(
                    hintText: '0',
                    border: UnderlineInputBorder(),
                    isDense: true,
                    constraints: BoxConstraints(minWidth: 90),
                  ),
                  onChanged: (v) => vm.setAmount(double.tryParse(v.trim()) ?? 0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Frecuencia: describe ESTE cobro, no cambia la cuota del residente.
          Text('Frecuencia', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: freqValue,
            isExpanded: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              helperText: state.oneOff
                  ? 'Depósito, penalización o cuota extra: no baja el adeudo de ${vocab.feeLower}.'
                  : null,
              helperMaxLines: 2,
            ),
            items: [
              for (final f in BillingFrequency.rentalOptions)
                DropdownMenuItem(value: f.value, child: Text('${vocab.fee} ${f.label.toLowerCase()}')),
              const DropdownMenuItem(value: _oneOffValue, child: Text('Pago único')),
            ],
            onChanged: (v) => vm.setFrequency(
              v == null || v == _oneOffValue ? null : BillingFrequency.fromValue(v),
            ),
          ),
          const SizedBox(height: 20),

          Text('Concepto', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _concept,
            decoration: InputDecoration(hintText: 'Ej. ${vocab.fee} de junio, depósito...'),
          ),
          const SizedBox(height: 20),

          Text('Forma de pago', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Consumer(builder: (context, ref, _) {
            final methods = ref.watch(paymentMethodsProvider).valueOrNull
                    ?.where((m) => m.isActive)
                    .toList()
                  ?..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
            if (methods == null) {
              return const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()));
            }
            return Row(
              children: [
                for (final m in methods) ...[
                  Expanded(
                    child: _MethodCard(
                      icon: _methodIcon(m.code),
                      label: m.label,
                      selected: method == m.code,
                      onTap: () => vm.setMethod(m.code),
                    ),
                  ),
                  if (m != methods.last) const SizedBox(width: 12),
                ],
              ],
            );
          }),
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
          color: selected ? AppTheme.primarySoft : Theme.of(context).colorScheme.surfaceContainerLowest,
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
