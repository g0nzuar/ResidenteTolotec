import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/share_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/whatsapp.dart';
import '../../models/member.dart';
import '../../models/receipt.dart';
import '../../providers/session_providers.dart';

/// Recibo de pago (Stitch: "recibo_de_pago"). Muestra el comprobante y permite
/// enviarlo por WhatsApp (canal central) o imprimirlo.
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
    final period = receipt.description ?? 'Cuota de agua';
    final fecha = receipt.generatedAt ?? DateTime.now();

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
                  padding: const EdgeInsets.all(24),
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
                      Text(AppInfo.name, style: theme.textTheme.titleLarge),
                      Text('RECIBO DE PAGO',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            letterSpacing: 1.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          )),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text('Pago registrado',
                                style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      _Field(label: 'Nombre del vecino', value: member.name),
                      const Divider(height: 32),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _Field(label: 'Periodo', value: period)),
                          _Field(
                            label: 'Monto',
                            value: '\$${amount.toStringAsFixed(2)}',
                            valueColor: AppTheme.primary,
                            alignEnd: true,
                          ),
                        ],
                      ),
                      const Divider(height: 32),
                      _Field(
                        label: 'Fecha y hora',
                        value: '${fecha.day}/${fecha.month}/${fecha.year}, '
                            '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}',
                      ),
                      const SizedBox(height: 16),
                      _Field(label: 'Referencia', value: '#${receipt.id}'),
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
            onPressed: () async {
              final user = ref.read(sessionProvider);
              final bytes = await PdfService.buildReceipt(
                receipt: receipt,
                member: member,
                amount: amount,
                committeeName: committee?.name ?? 'Comité de agua',
                adminName: user?.name ?? '',
                period: period,
                committeeVerified: committee?.isVerified ?? true,
              );
              // El recibo se manda como IMAGEN (se previsualiza en WhatsApp).
              await ShareService.sharePdfAsImage(
                bytes,
                filename: 'recibo-${member.name}',
                caption: WhatsApp.receiptMessage(
                  memberName: member.name,
                  committeeName: committee?.name ?? 'tu comité',
                  amount: amount,
                  period: period,
                ),
              );
            },
            icon: const Icon(Icons.send),
            label: const Text('Enviar por WhatsApp'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final user = ref.read(sessionProvider);
              final bytes = await PdfService.buildReceipt(
                receipt: receipt,
                member: member,
                amount: amount,
                committeeName: committee?.name ?? 'Comité de agua',
                adminName: user?.name ?? '',
                period: period,
                committeeVerified: committee?.isVerified ?? true,
              );
              await PdfService.share(bytes, filename: 'recibo-${receipt.id}.pdf');
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Descargar / compartir PDF'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final user = ref.read(sessionProvider);
              final bytes = await PdfService.buildReceipt(
                receipt: receipt,
                member: member,
                amount: amount,
                committeeName: committee?.name ?? 'Comité de agua',
                adminName: user?.name ?? '',
                period: period,
                committeeVerified: committee?.isVerified ?? true,
              );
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

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    this.valueColor,
    this.alignEnd = false,
  });
  final String label;
  final String value;
  final Color? valueColor;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(value,
            style: theme.textTheme.titleMedium?.copyWith(color: valueColor, fontWeight: FontWeight.w700)),
      ],
    );
  }
}
