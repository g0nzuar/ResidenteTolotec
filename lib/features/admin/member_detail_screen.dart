import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/committee_vocab.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/receipt.dart';
import '../../models/room.dart';
import '../../providers/data_providers.dart';
import '../../providers/payment_actions.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import 'edit_member_screen.dart';
import 'member_contract_screen.dart';
import 'register_payment_screen.dart';
import 'rooms_screen.dart';
import 'view_models/billing_view_model.dart';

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

    final vocab = CommitteeVocab.forKind(ref.watch(activeCommitteeProvider).valueOrNull?.propertyKind ?? PropertyKind.rental);
    final methodLabels = {
      for (final m in ref.watch(paymentMethodsProvider).valueOrNull ?? const []) m.code: m.label,
    };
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
            tooltip: 'Opciones del residente',
            onSelected: (v) {
              if (v == 'edit') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => EditMemberScreen(member: member)),
                );
              } else if (v == 'archive') {
                _confirmArchive(context, ref, member, vocab);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Editar residente'))),
              PopupMenuItem(value: 'archive', child: ListTile(leading: Icon(Icons.person_off_outlined), title: Text('Dar de baja'))),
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
          _statusHero(context, member, vocab),
          const SizedBox(height: 16),
          _billingCard(context, ref, member, vocab),
          const SizedBox(height: 16),
          // IntrinsicHeight: sin él, `stretch` dentro de un ListView (altura
          // infinita) truena el layout y la fila ENTERA no se pintaba.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _contractCard(context, ref, member)),
                const SizedBox(width: 12),
                Expanded(child: _roomCard(context, ref, member)),
              ],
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
                          title: Text(
                              '\$${p.amount.toStringAsFixed(0)} · ${p.concept ?? (p.isOneOff ? 'Pago único' : '${vocab.fee} ${p.monthCovered}')}'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${methodLabels[p.method] ?? p.method}'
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
                                          'Acuse del residente · ${formatDateTime(receipt!.acknowledgedAt)}',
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

  /// Héroe de ESTADO DE CUENTA (Stitch v2): el adeudo arriba, con color +
  /// texto y una línea de orientación en lenguaje humano.
  Widget _statusHero(BuildContext context, Member member, CommitteeVocab vocab) {
    final theme = Theme.of(context);
    final debe = member.isDelinquent;
    final color = debe ? Colors.red.shade700 : Colors.green.shade700;
    final headline = debe && member.debtTotal > 0
        ? 'Debe \$${member.debtTotal.toStringAsFixed(0)} — ${member.monthsPastDue} ${member.monthsPastDue == 1 ? 'mes' : 'meses'}'
        : member.debtLabel;
    return Card(
      color: debe ? Colors.red.shade50 : Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ESTADO DE CUENTA',
                style: theme.textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.2,
                  color: color.withValues(alpha: 0.8),
                )),
            const SizedBox(height: 6),
            Text(headline,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                )),
            const SizedBox(height: 4),
            Text(
              debe
                  ? 'Conviene ponerse al corriente para evitar que el adeudo crezca.'
                  : 'Todo en orden con su ${vocab.feeLower}.',
              style: TextStyle(color: color.withValues(alpha: 0.9)),
            ),
            const SizedBox(height: 8),
            Text(
              'Residente #${member.serviceNumber}'
              '${member.address != null && member.address!.isNotEmpty ? ' · ${member.address}' : ''}',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  /// Tarjeta "Su renta" (Stitch v2): monto grande con periodicidad y columnas
  /// de próximo pago / fin de contrato, con botón para configurarla/cambiarla
  /// y el historial de cambios. Ver CLAUDE.md > Cuota por residente.
  Widget _billingCard(BuildContext context, WidgetRef ref, Member member, CommitteeVocab vocab) {
    final theme = Theme.of(context);
    final history = ref.watch(memberBillingHistoryProvider(member.id)).valueOrNull ?? const [];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.payments_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Su ${vocab.feeLower}', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            if (member.hasBilling) ...[
              Text.rich(
                TextSpan(
                  text: '\$${member.billingAmount!.toStringAsFixed(0)}',
                  style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                  children: [
                    TextSpan(
                      text: ' / ${member.billingFrequency!.label}',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Próximo pago',
                            style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
                        Text(formatDate(member.nextDueDate),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Fin de contrato',
                            style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
                        Text(member.billingEndDate == null ? 'Sin fecha' : formatDate(member.billingEndDate),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ] else
              Text('Sin cuota configurada.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _editBilling(context, ref, member, vocab),
                icon: Icon(member.hasBilling ? Icons.edit_outlined : Icons.add),
                label: Text(member.hasBilling ? 'Cambiar cuota' : 'Configurar cuota'),
              ),
            ),
            if (history.isNotEmpty) ...[
              const Divider(height: 24),
              Text('Historial de cuota', style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              for (final h in history.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '\$${h.oldAmount.toStringAsFixed(0)} → \$${h.newAmount.toStringAsFixed(0)}'
                    '${h.changedAt != null ? ' · ${formatDate(h.changedAt)}' : ''}'
                    '${h.reason != null && h.reason!.isNotEmpty ? ' · ${h.reason}' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// Tarjeta de acceso "Su habitación" (Stitch v2, gemela de "Su contrato"):
  /// muestra la unidad asignada; tocarla abre la hoja para asignar/cambiar.
  Widget _roomCard(BuildContext context, WidgetRef ref, Member member) {
    final rooms = ref.watch(roomsProvider).valueOrNull ?? const <Room>[];
    final assigned = rooms.where((r) => r.id == member.roomId).firstOrNull;
    return _AccessCard(
      icon: Icons.meeting_room_outlined,
      title: 'Su habitación',
      subtitle: assigned?.name ?? 'Sin asignar',
      onTap: () => _assignRoom(context, ref, member, rooms),
    );
  }

  /// Hoja para elegir la habitación del residente (o dejarla sin asignar), con
  /// acceso al catálogo para crear/editar habitaciones.
  Future<void> _assignRoom(BuildContext context, WidgetRef ref, Member member, List<Room> rooms) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Asignar habitación', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ),
            if (rooms.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Text('Aún no hay habitaciones en este inmueble. Créalas en "Administrar habitaciones".'),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: Icon(member.roomId == null ? Icons.radio_button_checked : Icons.radio_button_off),
                    title: const Text('Sin asignar'),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _doAssignRoom(context, ref, member, null);
                    },
                  ),
                  for (final r in rooms)
                    ListTile(
                      leading: Icon(member.roomId == r.id ? Icons.radio_button_checked : Icons.radio_button_off),
                      title: Text(r.name),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _doAssignRoom(context, ref, member, r.id);
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.meeting_room_outlined),
              title: const Text('Administrar habitaciones'),
              onTap: () {
                Navigator.pop(sheetCtx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RoomsScreen()));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _doAssignRoom(BuildContext context, WidgetRef ref, Member member, String? roomId) async {
    try {
      await ref.read(memberRepositoryProvider).assignRoom(member: member, roomId: roomId);
      ref.invalidate(membersProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(roomId == null ? 'Habitación quitada' : 'Habitación asignada')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo asignar: $e')));
    }
  }

  /// Tarjeta de acceso "Su contrato" (Stitch v2): resumen del número de
  /// imágenes con acceso a verlas/subirlas. Ver CLAUDE.md > Contrato firmado.
  Widget _contractCard(BuildContext context, WidgetRef ref, Member member) {
    final count = ref.watch(memberContractsProvider(member.id)).valueOrNull?.length;
    return _AccessCard(
      icon: Icons.description_outlined,
      title: 'Su contrato',
      subtitle: count == null
          ? 'Ver documentos'
          : count == 0
              ? 'Sin imágenes aún'
              : '$count ${count == 1 ? 'imagen' : 'imágenes'}',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MemberContractScreen(member: member)),
      ),
    );
  }

  /// Hoja para fijar/cambiar la cuota: monto, periodicidad (las 7 de renta),
  /// primer vencimiento y fin de contrato opcional, con vista previa del
  /// siguiente vencimiento.
  Future<void> _editBilling(BuildContext context, WidgetRef ref, Member member, CommitteeVocab vocab) async {
    final amountCtrl =
        TextEditingController(text: member.billingAmount != null ? member.billingAmount!.toStringAsFixed(0) : '');
    final reasonCtrl = TextEditingController();
    var frequency = member.billingFrequency ?? BillingFrequency.monthly;
    var nextDue = member.nextDueDate ?? DateTime.now();
    DateTime? endDate = member.billingEndDate;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final preview = frequency.nextDate(nextDue);
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.hasBilling ? 'Cambiar cuota' : 'Configurar cuota',
                      style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text('${member.name} · Residente #${member.serviceNumber}',
                      style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Cuota de ${vocab.feeLower}', prefixText: '\$ '),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BillingFrequency>(
                    initialValue: frequency,
                    decoration: const InputDecoration(labelText: 'Cada cuánto se paga'),
                    items: [
                      for (final f in BillingFrequency.rentalOptions)
                        DropdownMenuItem(value: f, child: Text(f.label)),
                    ],
                    onChanged: (v) => setLocal(() => frequency = v ?? frequency),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: const Text('Primer vencimiento'),
                    subtitle: Text(formatDate(nextDue)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: nextDue,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        helpText: 'Primer vencimiento',
                      );
                      if (picked != null) setLocal(() => nextDue = picked);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_busy),
                    title: const Text('Fin de contrato (opcional)'),
                    subtitle: Text(endDate == null ? 'Sin fecha de fin' : formatDate(endDate)),
                    trailing: endDate == null
                        ? const Icon(Icons.chevron_right)
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: 'Quitar fin de contrato',
                            onPressed: () => setLocal(() => endDate = null),
                          ),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: endDate ?? nextDue,
                        firstDate: nextDue,
                        lastDate: DateTime(2100),
                        helpText: 'Fin de contrato',
                      );
                      if (picked != null) setLocal(() => endDate = picked);
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tras el primer vencimiento, el siguiente sería el ${formatDate(preview)}.',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(labelText: 'Motivo del cambio (opcional)'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Guardar cuota'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (saved == true) {
      final result = await ref.read(changeBillingProvider).call(
            member: member,
            rawAmount: amountCtrl.text,
            frequency: frequency,
            nextDueDate: nextDue,
            endDate: endDate,
            reason: reasonCtrl.text,
          );
      if (context.mounted) {
        final msg = switch (result) {
          ChangeBillingResult.ok => 'Cuota guardada. Se le avisó al residente.',
          ChangeBillingResult.invalidAmount => 'Escribe una cuota válida mayor a cero.',
          ChangeBillingResult.endBeforeStart => 'El fin de contrato no puede ser antes del primer vencimiento.',
        };
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
    amountCtrl.dispose();
    reasonCtrl.dispose();
  }

  /// Da de baja (marca inactivo) al inquilino: desaparece de las listas activas y
  /// se detienen sus recordatorios de renta, pero se conserva su historial.
  /// Reversible desde "Ver dados de baja".
  Future<void> _confirmArchive(BuildContext context, WidgetRef ref, Member member, CommitteeVocab vocab) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Dar de baja al ${vocab.resident.toLowerCase()}'),
        content: Text('${member.name} dejará de aparecer en tus listas y ya no recibirá '
            'recordatorios de ${vocab.feeLower}, pero se conserva su historial de pagos y recibos. '
            'Podrás reactivarlo después.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Dar de baja')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(memberRepositoryProvider).update(member.copyWith(status: MemberStatus.inactive));
      ref.invalidate(membersProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${vocab.resident} dado de baja')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo dar de baja: $e')));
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
        const SnackBar(content: Text('Pago anulado. El adeudo del residente se actualizó.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo anular: $e')));
    }
  }
}

/// Tarjeta de acceso (Stitch v2): ícono en cuadro tintado, título y subtítulo.
/// Se usa en pareja para "Su contrato" y "Su habitación".
class _AccessCard extends StatelessWidget {
  const _AccessCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 24),
              ),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
