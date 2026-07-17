import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/member.dart';
import '../../models/receipt.dart';
import 'receipt_screen.dart';

/// Éxito al registrar un pago (Stitch v2: "pago_registrado"): palomita grande,
/// resumen del cobro y las dos salidas del flujo de ~10 segundos — compartir el
/// recibo por WhatsApp o terminar. El recibo completo queda a un toque.
class PaymentSuccessScreen extends ConsumerWidget {
  const PaymentSuccessScreen({
    super.key,
    required this.receipt,
    required this.member,
    required this.amount,
  });

  final Receipt receipt;
  final Member member;
  final double amount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final concepto = receipt.description ?? 'Renta';
    final fecha = receipt.generatedAt ?? DateTime.now();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Center(
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: const BoxDecoration(
                  color: AppTheme.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline, size: 72, color: AppTheme.primary),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text('¡Pago registrado!',
                  style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'El pago de ${member.name} quedó guardado.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 28),

            // Resumen del cobro.
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Resumen del cobro', style: theme.textTheme.titleMedium),
                        const Icon(Icons.receipt_long_outlined, color: AppTheme.primary),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _SummaryField(label: 'CONCEPTO', value: concepto)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _SummaryField(
                              label: 'FECHA', value: formatDate(fecha), alignEnd: true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text('MONTO PAGADO',
                        style: theme.textTheme.labelMedium?.copyWith(
                          letterSpacing: 1.1,
                          color: theme.colorScheme.onSurfaceVariant,
                        )),
                    Text('\$${amount.toStringAsFixed(2)}',
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w800,
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.whatsapp),
              onPressed: () =>
                  shareReceiptByWhatsApp(ref, receipt: receipt, member: member, amount: amount),
              icon: const Icon(Icons.send),
              label: const Text('Compartir recibo por WhatsApp'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => ReceiptScreen(receipt: receipt, member: member, amount: amount),
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Ver el recibo completo'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Listo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryField extends StatelessWidget {
  const _SummaryField({required this.label, required this.value, this.alignEnd = false});
  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 1.1,
              color: theme.colorScheme.onSurfaceVariant,
            )),
        const SizedBox(height: 2),
        Text(value,
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}
