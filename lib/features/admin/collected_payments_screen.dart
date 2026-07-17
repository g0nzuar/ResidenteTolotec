import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/member.dart';
import '../../models/payment.dart';
import '../../models/room.dart';
import '../../providers/data_providers.dart';
import 'member_detail_screen.dart';

/// Cobros realizados este mes en el inmueble activo (se abre desde la tarjeta
/// "Cobrado este mes"). Cada cobro muestra monto, residente, habitación y
/// concepto; tocar uno abre el estado de cuenta del residente.
class CollectedPaymentsScreen extends ConsumerWidget {
  const CollectedPaymentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final paymentsAsync = ref.watch(committeePaymentsProvider);
    final members = ref.watch(membersProvider).valueOrNull ?? const <Member>[];
    final rooms = ref.watch(roomsProvider).valueOrNull ?? const <Room>[];
    final memberById = {for (final m in members) m.id: m};
    final roomNames = {for (final r in rooms) r.id: r.name};

    return Scaffold(
      appBar: AppBar(title: const Text('Cobros de este mes')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(committeePaymentsProvider);
          ref.invalidate(membersProvider);
        },
        child: paymentsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('No se pudieron cargar los cobros: $e')),
          data: (all) {
            final now = DateTime.now();
            final delMes = all
                .where((p) =>
                    p.paymentDate.toLocal().year == now.year &&
                    p.paymentDate.toLocal().month == now.month)
                .toList()
              ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
            final total = delMes.fold<double>(0, (s, p) => s + p.amount);

            if (delMes.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 160),
                Center(
                  child: Text('Aún no registras cobros este mes.',
                      style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                ),
              ]);
            }
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: AppTheme.primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${delMes.length} ${delMes.length == 1 ? 'cobro' : 'cobros'}',
                            style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primary)),
                        Text('\$${total.toStringAsFixed(0)}',
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(color: AppTheme.primary, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final p in delMes)
                  _CollectedTile(
                    payment: p,
                    member: memberById[p.memberId],
                    roomName: roomNames[memberById[p.memberId]?.roomId],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CollectedTile extends ConsumerWidget {
  const _CollectedTile({required this.payment, this.member, this.roomName});
  final Payment payment;
  final Member? member;
  final String? roomName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final concepto = payment.concept ?? (payment.isOneOff ? 'Pago único' : 'Renta');
    final lugar = roomName == null ? '' : ' · $roomName';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green.shade50,
          child: Icon(Icons.check_circle_outline, color: Colors.green.shade700),
        ),
        title: Text(member?.name ?? 'Residente',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        subtitle: Text('$concepto$lugar\n${formatDateTime(payment.paymentDate)}'),
        isThreeLine: true,
        trailing: Text('\$${payment.amount.toStringAsFixed(0)}',
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w700, color: Colors.green.shade700)),
        onTap: member == null
            ? null
            : () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: member!.id)),
                ),
      ),
    );
  }
}
