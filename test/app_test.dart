// Tests de lógica de dominio (modelos y enums).
import 'package:flutter_test/flutter_test.dart';
import 'package:inquilino_tolotec/models/member.dart';
import 'package:inquilino_tolotec/models/payment.dart';
import 'package:inquilino_tolotec/models/receipt.dart';
import 'package:inquilino_tolotec/models/enums.dart';

void main() {
  group('Member', () {
    test('etiqueta de adeudo en español según meses vencidos', () {
      const alCorriente = Member(id: 'm', committeeId: 'c', name: 'A', serviceNumber: 1);
      const debeUno = Member(id: 'm', committeeId: 'c', name: 'B', serviceNumber: 2, monthsPastDue: 1);
      const debeVarios = Member(id: 'm', committeeId: 'c', name: 'C', serviceNumber: 3, monthsPastDue: 3);

      expect(alCorriente.debtLabel, 'Al corriente');
      expect(alCorriente.isUpToDate, isTrue);
      expect(debeUno.debtLabel, 'Debe 1 mes');
      expect(debeVarios.debtLabel, 'Debe 3 meses');
      expect(debeVarios.isDelinquent, isTrue);
    });
  });

  group('Payment', () {
    final payment = Payment(
      id: 'p',
      committeeId: 'c',
      memberId: 'm',
      amount: 150,
      paymentDate: DateTime(2026, 6, 1),
      monthCovered: '2026-06',
      registeredById: 'u',
      syncedAt: DateTime(2026, 6, 1),
    );

    test('anular conserva el registro con motivo (audit trail)', () {
      final cancelled = payment.cancel(reason: 'duplicado', byUserId: 'u');

      expect(cancelled.isCancelled, isTrue);
      expect(cancelled.cancellationReason, 'duplicado');
      expect(cancelled.cancelledById, 'u');
      expect(cancelled.id, payment.id, reason: 'no se borra, se conserva el id');
      expect(cancelled.isPendingSync, isTrue, reason: 'la anulación debe re-sincronizarse');
    });

    test('un pago recién registrado offline está pendiente de sync', () {
      final offline = Payment(
        id: 'p2',
        committeeId: 'c',
        memberId: 'm',
        amount: 150,
        paymentDate: DateTime(2026, 6, 2),
        monthCovered: '2026-06',
        registeredById: 'u',
      );
      expect(offline.isPendingSync, isTrue);
    });
  });

  group('Receipt', () {
    const receipt = Receipt(
      id: 'r',
      paymentId: 'p',
      committeeId: 'c',
      memberId: 'm',
      issuedByAdminId: 'u-admin',
      description: 'Cuota de agua',
    );

    test('arranca sin acuse', () {
      expect(receipt.isAcknowledged, isFalse);
    });

    test('acuse recibido registra quién y cuándo', () {
      final acked = receipt.acknowledge(byUserId: 'u-vecino', at: DateTime(2026, 6, 10));

      expect(acked.isAcknowledged, isTrue);
      expect(acked.acknowledgedById, 'u-vecino');
      expect(acked.acknowledgedAt, DateTime(2026, 6, 10));
      expect(acked.issuedByAdminId, 'u-admin', reason: 'conserva el admin emisor');
    });
  });

  group('Enums', () {
    test('SubscriptionTier define el límite de tomas', () {
      expect(SubscriptionTier.free.maxMembers, 30);
      expect(SubscriptionTier.complete.isUnlimited, isTrue);
    });

    test('fromValue tolera valores desconocidos', () {
      expect(UserRole.fromValue('xyz'), UserRole.member);
      expect(BillingFrequency.fromValue('monthly'), BillingFrequency.monthly);
    });
  });
}
