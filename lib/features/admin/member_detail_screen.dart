import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/receipt.dart';
import '../../providers/data_providers.dart';
import '../../providers/payment_actions.dart';
import '../../providers/repository_providers.dart';
import 'edit_member_screen.dart';
import 'register_payment_screen.dart';

/// Estado de cuenta del vecino: datos, adeudo e historial de pagos, con el
/// botón para registrar un pago.
class MemberDetailScreen extends ConsumerWidget {
  const MemberDetailScreen({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(membersProvider);
    final member = membersAsync.maybeWhen(
      data: (list) => list.where((m) => m.id == memberId).firstOrNull,
      orElse: () => null,
    );

    if (member == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final paymentsAsync = ref.watch(memberPaymentsProvider(memberId));
    // Recibos del vecino, indexados por pago, para mostrar el acuse del vecino.
    final receiptsByPayment = <String, Receipt>{
      for (final r in ref.watch(memberReceiptsProvider(memberId)).valueOrNull ?? const <Receipt>[])
        r.paymentId: r,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(member.name),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Opciones del vecino',
            onSelected: (v) {
              if (v == 'edit') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => EditMemberScreen(member: member)),
                );
              } else if (v == 'archive') {
                _confirmArchive(context, ref, member);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Editar vecino'))),
              PopupMenuItem(value: 'archive', child: ListTile(leading: Icon(Icons.archive_outlined), title: Text('Archivar vecino'))),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RegisterPaymentScreen(member: member)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Registrar pago'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Toma #${member.serviceNumber}', style: Theme.of(context).textTheme.titleMedium),
                  if (member.address != null) ...[
                    const SizedBox(height: 4),
                    Text(member.address!),
                  ],
                  const SizedBox(height: 12),
                  Chip(
                    label: Text(member.debtLabel),
                    backgroundColor: member.isDelinquent ? Colors.red[50] : Colors.green[50],
                    labelStyle: TextStyle(
                      color: member.isDelinquent ? Colors.red[700] : Colors.green[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Historial de pagos', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          paymentsAsync.when(
            loading: () => const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
            error: (e, _) => Text('No se pudo cargar el historial: $e'),
            data: (payments) {
              if (payments.isEmpty) {
                return Text('Aún no hay pagos registrados.', style: TextStyle(color: Colors.grey[600]));
              }
              return Column(
                children: [
                  for (final p in payments)
                    Builder(builder: (context) {
                      final receipt = receiptsByPayment[p.id];
                      final acked = !p.isCancelled && (receipt?.isAcknowledged ?? false);
                      return Card(
                        child: ListTile(
                          isThreeLine: acked,
                          leading: Icon(
                            p.isCancelled ? Icons.cancel : Icons.check_circle,
                            color: p.isCancelled ? Colors.grey : Colors.green,
                          ),
                          title: Text('\$${p.amount.toStringAsFixed(0)} · ${p.monthCovered}'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${p.method.label}'
                                '${p.isPendingSync ? ' · pendiente de sincronizar' : ''}'
                                '${p.isCancelled ? ' · ANULADO${p.cancellationReason != null ? ': ${p.cancellationReason}' : ''}' : ''}',
                              ),
                              // Insignia de acuse: SOLO cuando el vecino confirmó la
                              // recepción del recibo. Si no, no se muestra nada.
                              if (acked)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.done_all, size: 16, color: Colors.green.shade700),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'Acuse del vecino · ${formatDateTime(receipt!.acknowledgedAt)}',
                                          style: TextStyle(
                                            color: Colors.green.shade700,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          trailing: p.isCancelled
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.more_vert),
                                  tooltip: 'Opciones del pago',
                                  onPressed: () => _showPaymentOptions(context, ref, p, member),
                                ),
                        ),
                      );
                    }),
                ],
              );
            },
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  /// Archiva (marca inactivo) al vecino: desaparece de las listas activas pero
  /// conserva su historial. Reversible.
  Future<void> _confirmArchive(BuildContext context, WidgetRef ref, Member member) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Archivar vecino'),
        content: Text('${member.name} dejará de aparecer en tus listas, pero se conserva su '
            'historial de pagos y recibos. Podrás reactivarlo después.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Archivar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(memberRepositoryProvider).update(member.copyWith(status: MemberStatus.inactive));
      ref.invalidate(membersProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vecino archivado')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo archivar: $e')));
    }
  }

  /// Hoja de opciones de un pago: por ahora, anularlo (audit trail).
  void _showPaymentOptions(BuildContext context, WidgetRef ref, Payment payment, Member member) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.block, color: Colors.red),
              title: const Text('Anular este pago'),
              subtitle: const Text('Queda registrado con motivo (no se borra)'),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                _confirmCancel(context, ref, payment, member);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Pide el motivo y anula el pago, reintegrando el adeudo del vecino.
  Future<void> _confirmCancel(BuildContext context, WidgetRef ref, Payment payment, Member member) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Anular pago'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pago de \$${payment.amount.toStringAsFixed(0)} (${payment.monthCovered}).'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Motivo de la anulación',
                hintText: 'Ej. registrado por error',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final text = reasonCtrl.text.trim();
              if (text.isEmpty) return;
              Navigator.of(dialogCtx).pop(text);
            },
            child: const Text('Anular pago'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null) return;

    try {
      await ref.read(cancelPaymentProvider).call(payment: payment, member: member, reason: reason);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pago anulado. El adeudo del vecino se actualizó.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo anular: $e')));
    }
  }
}
