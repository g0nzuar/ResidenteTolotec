import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ids.dart';
import '../models/enums.dart';
import '../models/member.dart';
import '../models/payment.dart';
import '../models/receipt.dart';
import 'data_providers.dart';
import 'repository_providers.dart';
import 'session_providers.dart';

/// Caso de uso "registrar pago" (flujo de ~10 segundos del tesorero).
///
/// Atómicamente: crea el [Payment], genera su [Receipt], actualiza el adeudo del
/// vecino y refresca las vistas. Hoy sobre repos mock; la firma no cambia al
/// pasar a Supabase.
final registerPaymentProvider = Provider<RegisterPayment>(RegisterPayment.new);

class RegisterPayment {
  RegisterPayment(this.ref);
  final Ref ref;

  /// Periodo cubierto por defecto: el mes actual en formato 'YYYY-MM'.
  static String currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  Future<Receipt> call({
    required Member member,
    required double amount,
    String method = 'cash',
    String? monthCovered,
    String? description,
    String? details,
    String? concept,
    bool isOneOff = false,
  }) async {
    final user = ref.read(sessionProvider);
    if (user == null) throw StateError('No hay sesión activa');
    final now = DateTime.now();

    final payment = Payment(
      id: newId(),
      committeeId: member.committeeId,
      memberId: member.id,
      amount: amount,
      paymentDate: now,
      monthCovered: monthCovered ?? currentMonth(),
      registeredById: user.id,
      method: method,
      notes: details,
      concept: concept,
      isOneOff: isOneOff,
      // syncedAt null: pendiente de sincronizar (offline-first).
    );
    await ref.read(paymentRepositoryProvider).register(payment);

    final receipt = Receipt(
      id: newId(),
      paymentId: payment.id,
      committeeId: member.committeeId,
      memberId: member.id,
      issuedByAdminId: user.id,
      issuedByName: user.name,
      issuedByRole: user.roleDefault.label,
      description: description ?? concept ?? (isOneOff ? 'Pago único' : 'Renta'),
      details: details,
      generatedAt: now,
    );
    await ref.read(receiptRepositoryProvider).create(receipt);

    // El pago de renta cubre un periodo: baja el adeudo del residente. Un PAGO
    // ÚNICO (depósito, penalización) no toca el adeudo ni el vencimiento.
    if (!isOneOff) {
      final months = (member.monthsPastDue - 1).clamp(0, 1 << 30);
      await ref.read(memberRepositoryProvider).update(
            member.copyWith(
              monthsPastDue: months,
              debtTotal: (member.debtTotal - amount).clamp(0, double.infinity),
              status: months == 0 ? MemberStatus.active : MemberStatus.delinquent,
            ),
          );
    }

    // Refresca listas y resúmenes.
    ref.invalidate(membersProvider);
    ref.invalidate(committeePaymentsProvider);
    ref.invalidate(memberPaymentsProvider(member.id));

    return receipt;
  }
}

/// Caso de uso "anular pago" (audit trail: no se borra, se marca anulado con
/// motivo y quién lo anuló). Reintegra el adeudo del vecino que el pago cubría.
final cancelPaymentProvider = Provider<CancelPayment>(CancelPayment.new);

class CancelPayment {
  CancelPayment(this.ref);
  final Ref ref;

  Future<void> call({
    required Payment payment,
    required Member member,
    required String reason,
  }) async {
    final user = ref.read(sessionProvider);
    if (user == null) throw StateError('No hay sesión activa');

    await ref.read(paymentRepositoryProvider).cancel(
          paymentId: payment.id,
          reason: reason,
          byUserId: user.id,
        );

    // El pago cubría un periodo: al anularlo, el adeudo vuelve a subir.
    final months = member.monthsPastDue + 1;
    await ref.read(memberRepositoryProvider).update(
          member.copyWith(
            monthsPastDue: months,
            debtTotal: member.debtTotal + payment.amount,
            status: MemberStatus.delinquent,
          ),
        );

    ref.invalidate(membersProvider);
    ref.invalidate(committeePaymentsProvider);
    ref.invalidate(memberPaymentsProvider(member.id));
  }
}
