import 'package:flutter_test/flutter_test.dart';

import 'package:inquilino_tolotec/core/pdf/pdf_service.dart';
import 'package:inquilino_tolotec/data/mock/in_memory_repositories.dart';
import 'package:inquilino_tolotec/data/mock/mock_store.dart';
import 'package:inquilino_tolotec/models/enums.dart';
import 'package:inquilino_tolotec/models/member.dart';
import 'package:inquilino_tolotec/models/committee.dart';
import 'package:inquilino_tolotec/models/room.dart';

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

  group('Habitaciones (catálogo por inmueble)', () {
    test('agregar una habitación y asignarla/desasignarla a un residente', () async {
      final rooms = InMemoryRoomRepository();
      final members = InMemoryMemberRepository();

      final room = await rooms.add(Room(id: 'room-test', committeeId: 'c-1', name: 'Depto Prueba'));
      final list = await rooms.byCommittee('c-1');
      expect(list.any((r) => r.id == room.id), isTrue);

      final target = (await members.byCommittee('c-1')).firstWhere((m) => m.roomId == null);
      final assigned = await members.assignRoom(member: target, roomId: 'room-test');
      expect(assigned.roomId, 'room-test');
      expect((await members.byCommittee('c-1')).firstWhere((m) => m.id == target.id).roomId, 'room-test');

      // Desasignar (roomId null).
      final cleared = await members.assignRoom(member: assigned, roomId: null);
      expect(cleared.roomId, isNull);
    });

    test('eliminar una habitación desasigna a quien la tenía', () async {
      final rooms = InMemoryRoomRepository();
      final members = InMemoryMemberRepository();

      await rooms.add(Room(id: 'room-del', committeeId: 'c-1', name: 'Cuarto Temporal'));
      final target = (await members.byCommittee('c-1')).first;
      await members.assignRoom(member: target, roomId: 'room-del');

      await rooms.delete('room-del');
      expect((await rooms.byCommittee('c-1')).any((r) => r.id == 'room-del'), isFalse);
      expect((await members.byCommittee('c-1')).firstWhere((m) => m.id == target.id).roomId, isNull);
    });
  });

  group('Archivar/eliminar inmueble', () {
    test('archivar un inmueble lo oculta de la lista del administrador (conserva historial)', () async {
      final repo = InMemoryCommitteeRepository();
      final created = await repo.create(Committee(
        id: 'c-archivar',
        name: 'Inmueble a archivar',
        adminId: 'u-admin',
        tariffAmount: 0,
      ));
      expect((await repo.committeesForUser('u-admin')).any((c) => c.id == created.id), isTrue);

      await repo.archive(created.id);
      expect((await repo.committeesForUser('u-admin')).any((c) => c.id == created.id), isFalse);
      // Sigue existiendo (no se borró): visible en la auditoría global.
      expect((await repo.all()).any((c) => c.id == created.id && c.isArchived), isTrue);
    });

    test('eliminar un inmueble vacío lo borra por completo', () async {
      final repo = InMemoryCommitteeRepository();
      final created = await repo.create(Committee(
        id: 'c-borrar',
        name: 'Inmueble a borrar',
        adminId: 'u-admin',
        tariffAmount: 0,
      ));
      await repo.delete(created.id);
      expect((await repo.all()).any((c) => c.id == created.id), isFalse);
    });
  });
}
