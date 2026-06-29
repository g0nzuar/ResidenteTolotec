import 'package:flutter_test/flutter_test.dart';

import 'package:aguaadmin/core/pdf/pdf_service.dart';
import 'package:aguaadmin/data/mock/in_memory_repositories.dart';
import 'package:aguaadmin/data/mock/mock_store.dart';
import 'package:aguaadmin/models/enums.dart';
import 'package:aguaadmin/models/member.dart';

void main() {
  group('Tarifa', () {
    test('cambiar la cuota registra el cambio en el historial (audit trail)', () async {
      final repo = InMemoryCommitteeRepository();
      final committee = await repo.byId('c-1');
      expect(committee, isNotNull);
      final before = committee!.tariffAmount;

      final updated = await repo.changeTariff(
        committee: committee,
        newAmount: before + 50,
        frequency: BillingFrequency.bimonthly,
        byUserId: 'u-admin',
        reason: 'Aumento por electricidad',
      );

      expect(updated.tariffAmount, before + 50);
      expect(updated.billingFrequency, BillingFrequency.bimonthly);

      final history = await repo.tariffHistory('c-1');
      expect(history, isNotEmpty);
      expect(history.first.oldAmount, before);
      expect(history.first.newAmount, before + 50);
      expect(history.first.reason, 'Aumento por electricidad');
    });
  });

  group('Vecinos', () {
    test('agregar un vecino lo persiste en el comité', () async {
      final repo = InMemoryMemberRepository();
      final before = (await repo.byCommittee('c-1')).length;
      await repo.add(Member(
        id: 'm-test',
        committeeId: 'c-1',
        name: 'Vecino Nuevo',
        serviceNumber: 99,
      ));
      final after = await repo.byCommittee('c-1');
      expect(after.length, before + 1);
      expect(after.any((m) => m.id == 'm-test'), isTrue);
    });
  });

  group('Pagos', () {
    test('anular un pago lo marca cancelado con motivo y autor (audit trail)', () async {
      final repo = InMemoryPaymentRepository();
      final activo = MockStore.instance.payments.firstWhere((p) => !p.isCancelled);

      final anulado = await repo.cancel(
        paymentId: activo.id,
        reason: 'Registrado por error',
        byUserId: 'u-admin',
      );

      expect(anulado.isCancelled, isTrue);
      expect(anulado.cancellationReason, 'Registrado por error');
      expect(anulado.cancelledById, 'u-admin');
      // No se borra: sigue existiendo en el repositorio.
      final all = await repo.all();
      expect(all.any((p) => p.id == activo.id && p.isCancelled), isTrue);
    });
  });

  group('PDF', () {
    test('el recibo en PDF se genera con contenido (bytes no vacíos)', () async {
      // Necesario para cargar la fuente Plus Jakarta Sans desde los assets.
      TestWidgetsFlutterBinding.ensureInitialized();
      final receipt = MockStore.instance.receipts.first;
      final member = MockStore.instance.members.first;
      final bytes = await PdfService.buildReceipt(
        receipt: receipt,
        member: member,
        amount: 150,
        committeeName: 'Comité de prueba',
        adminName: 'Tesorero',
        period: '2026-06',
      );
      expect(bytes.lengthInBytes, greaterThan(500));
      // PDF válido empieza con el encabezado "%PDF".
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
