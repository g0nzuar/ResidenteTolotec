import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/format.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/share_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/whatsapp.dart';
import '../../models/member.dart';
import '../../models/receipt.dart';
import '../../providers/session_providers.dart';

/// Construye el PDF del recibo con los datos de la sesión y el inmueble activo.
Future<Uint8List> buildReceiptPdf(
  WidgetRef ref, {
  required Receipt receipt,
  required Member member,
  required double amount,
}) async {
  final committee = ref.read(activeCommitteeProvider).valueOrNull;
  final user = ref.read(sessionProvider);
  return PdfService.buildReceipt(
    receipt: receipt,
    member: member,
    amount: amount,
    committeeName: committee?.name ?? 'Inmueble',
    adminName: user?.name ?? '',
    period: receipt.description ?? 'Renta',
    committeeVerified: committee?.isVerified ?? true,
  );
}

/// Comparte el recibo como IMAGEN por WhatsApp (canal central; se previsualiza
/// en el chat). Lo usan la pantalla del recibo y la de éxito del pago.
Future<void> shareReceiptByWhatsApp(
  WidgetRef ref, {
  required Receipt receipt,
  required Member member,
  required double amount,
}) async {
  final committee = ref.read(activeCommitteeProvider).valueOrNull;
  final bytes = await buildReceiptPdf(ref, receipt: receipt, member: member, amount: amount);
  await ShareService.sharePdfAsImage(
    bytes,
    filename: 'recibo-${member.name}',
    caption: WhatsApp.receiptMessage(
      memberName: member.name,
      committeeName: committee?.name ?? 'tu inmueble',
      amount: amount,
      period: receipt.description ?? 'Renta',
    ),
  );
}

/// Recibo de pago (Stitch v2: "recibo_de_pago"): formato de recibo formal con
/// el monto como protagonista, concepto y método en columnas, y el acuse del
/// residente visible. Se comparte por WhatsApp (canal central) o se imprime.
class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({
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
    final committee = ref.read(activeCommitteeProvider).valueOrNull;
    final concepto = receipt.description ?? 'Renta';
    final fecha = receipt.generatedAt ?? DateTime.now();
    final acked = receipt.isAcknowledged;

    return Scaffold(
      appBar: AppBar(title: const Text('Recibo de pago')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(height: 6, color: AppTheme.primary),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primarySoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Image.asset(AppInfo.logoAsset, width: 48, height: 48),
                      ),
                      const SizedBox(height: 12),
                      Text('Recibo de pago', style: theme.textTheme.titleLarge),
                      Text(
                        (committee?.name ?? AppInfo.name).toUpperCase(),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          letterSpacing: 1.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Banda del monto: el protagonista del recibo.
                Container(
                  width: double.infinity,
                  color: AppTheme.primarySoft,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      Text('Monto total',
                          style: theme.textTheme.labelLarge?.copyWith(color: AppTheme.primary)),
                      const SizedBox(height: 4),
                      Text('\$${amount.toStringAsFixed(2)}',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w800,
                          )),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(acked ? Icons.done_all : Icons.check_circle,
                                color: Colors.green.shade700, size: 18),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                acked ? 'El residente confirmó de recibido' : 'Pago registrado',
                                style: TextStyle(
                                    color: Colors.green.shade700, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      _Field(label: 'Residente', value: member.name),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _Field(label: 'Concepto', value: concepto)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _Field(label: 'Fecha y hora', value: formatDateTime(fecha)),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: _DashedDivider(),
                      ),
                      _Field(label: 'Folio', value: '#${PdfService.shortRef(receipt.id)}'),
                      const SizedBox(height: 24),
                      Text(
                        AppInfo.receiptFooter,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.whatsapp),
            onPressed: () =>
                shareReceiptByWhatsApp(ref, receipt: receipt, member: member, amount: amount),
            icon: const Icon(Icons.send),
            label: const Text('Compartir por WhatsApp'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final bytes =
                  await buildReceiptPdf(ref, receipt: receipt, member: member, amount: amount);
              await PdfService.share(bytes, filename: 'recibo-${receipt.id}.pdf');
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Descargar / compartir PDF'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final bytes =
                  await buildReceiptPdf(ref, receipt: receipt, member: member, amount: amount);
              await PdfService.printDoc(bytes);
            },
            icon: const Icon(Icons.print_outlined),
            label: const Text('Imprimir recibo'),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Regresar al inicio',
                  style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Línea punteada separadora, como en los recibos de papel.
class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outlineVariant;
    return LayoutBuilder(
      builder: (_, constraints) {
        const dashWidth = 6.0, gap = 5.0;
        final count = (constraints.maxWidth / (dashWidth + gap)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(width: dashWidth, height: 1.4, child: ColoredBox(color: color)),
          ],
        );
      },
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}
