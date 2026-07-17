import 'package:flutter_test/flutter_test.dart';

import 'package:inquilino_tolotec/data/local/local_store.dart';
import 'package:inquilino_tolotec/data/mock/in_memory_repositories.dart';
import 'package:inquilino_tolotec/data/offline/offline_repositories.dart';
import 'package:inquilino_tolotec/data/repositories/repositories.dart';
import 'package:inquilino_tolotec/models/payment.dart';

/// Conectividad falsa controlable.
class _FakeConnectivity implements ConnectivityService {
  _FakeConnectivity(this.online);
  bool online;
  @override
  bool get isOnline => online;
  @override
  Stream<bool> get onChange => const Stream<bool>.empty();
}

/// Repo de pagos online falso (registra llamadas y datos en memoria).
class _FakePaymentRepo implements PaymentRepository {
  final List<Payment> store = [];
  int byCommitteeCalls = 0;

  @override
  Future<List<Payment>> byCommittee(String committeeId, {String? monthCovered}) async {
    byCommitteeCalls++;
    return store.where((p) => p.committeeId == committeeId).toList();
  }

  @override
  Future<List<Payment>> byMember(String memberId) async =>
      store.where((p) => p.memberId == memberId).toList();

  @override
  Future<List<Payment>> all() async => store.toList();

  @override
  Future<Payment> register(Payment payment) async {
    store.add(payment);
    return payment;
  }

  @override
  Future<Payment> cancel({required String paymentId, required String reason, required String byUserId}) async {
    final i = store.indexWhere((p) => p.id == paymentId);
    final c = store[i].cancel(reason: reason, byUserId: byUserId);
    store[i] = c;
    return c;
  }
}

OfflineInfra _infra(bool online) => OfflineInfra(
      cache: OfflineCache(MapKeyValueStore()),
      queue: SyncQueue(MapKeyValueStore()),
      connectivity: _FakeConnectivity(online),
    );

SyncRunner _runnerWith(OfflineInfra infra, PaymentRepository payment) => SyncRunner(
      infra: infra,
      committee: InMemoryCommitteeRepository(),
      member: InMemoryMemberRepository(),
      payment: payment,
      receipt: InMemoryReceiptRepository(),
      expense: InMemoryExpenseRepository(),
      announcement: InMemoryAnnouncementRepository(),
      notification: InMemoryNotificationRepository(),
      anomaly: InMemoryAnomalyRepository(),
    );

Payment _payment(String id, {String committee = 'c-1', String member = 'm-1'}) => Payment(
      id: id,
      committeeId: committee,
      memberId: member,
      amount: 150,
      paymentDate: DateTime(2026, 6, 27),
      monthCovered: '2026-06',
      registeredById: 'u-admin',
    );

void main() {
  group('Caché de lectura', () {
    test('online: trae del servidor y cachea para usar offline', () async {
      final infra = _infra(true);
      final fake = _FakePaymentRepo()..store.add(_payment('p1'));
      final repo = OfflinePaymentRepository(fake, infra, _runnerWith(infra, fake));

      final online = await repo.byCommittee('c-1');
      expect(online.map((p) => p.id), ['p1']);
      expect(fake.byCommitteeCalls, 1);

      // Ahora sin señal: debe servir lo cacheado sin volver a llamar al server.
      (infra.connectivity as _FakeConnectivity).online = false;
      final offline = await repo.byCommittee('c-1');
      expect(offline.map((p) => p.id), ['p1']);
      expect(fake.byCommitteeCalls, 1); // no hubo nueva llamada al servidor
    });

    test('offline sin caché previa: devuelve lista vacía (no crashea)', () async {
      final infra = _infra(false);
      final fake = _FakePaymentRepo();
      final repo = OfflinePaymentRepository(fake, infra, _runnerWith(infra, fake));
      expect(await repo.byCommittee('c-1'), isEmpty);
      expect(fake.byCommitteeCalls, 0);
    });
  });

  group('Escritura offline + cola', () {
    test('registrar pago sin señal: optimista en caché y encolado', () async {
      final infra = _infra(false);
      final fake = _FakePaymentRepo();
      final repo = OfflinePaymentRepository(fake, infra, _runnerWith(infra, fake));

      final p = _payment('p2');
      final result = await repo.register(p);

      expect(result.id, 'p2');
      expect(fake.store, isEmpty); // no llegó al servidor (offline)
      expect(infra.queue.length, 1); // quedó encolado
      // Optimista: ya se ve en la consulta por vecino aunque no haya server.
      final shown = await repo.byMember('m-1');
      expect(shown.map((p) => p.id), contains('p2'));
    });

    test('al recuperar señal, el SyncRunner reproduce la cola en el servidor', () async {
      final infra = _infra(false);
      final fake = _FakePaymentRepo();
      final runner = _runnerWith(infra, fake);
      final repo = OfflinePaymentRepository(fake, infra, runner);

      await repo.register(_payment('p3'));
      await repo.register(_payment('p4'));
      expect(infra.queue.length, 2);
      expect(fake.store, isEmpty);

      // Vuelve la señal y se sincroniza.
      (infra.connectivity as _FakeConnectivity).online = true;
      await runner.flush();

      expect(fake.store.map((p) => p.id), containsAll(['p3', 'p4']));
      expect(infra.queue.length, 0); // cola vaciada
    });

    test('anular pago sin señal: marca anulado en caché y encola', () async {
      final infra = _infra(true);
      final fake = _FakePaymentRepo()..store.add(_payment('p5'));
      final runner = _runnerWith(infra, fake);
      final repo = OfflinePaymentRepository(fake, infra, runner);

      // Primero cachea el pago con una lectura online.
      await repo.byMember('m-1');
      // Cae la señal y se anula.
      (infra.connectivity as _FakeConnectivity).online = false;
      final cancelled = await repo.cancel(paymentId: 'p5', reason: 'error', byUserId: 'u-admin');

      expect(cancelled.isCancelled, isTrue);
      expect(infra.queue.length, 1);

      // Sincroniza al volver la señal.
      (infra.connectivity as _FakeConnectivity).online = true;
      await runner.flush();
      expect(fake.store.firstWhere((p) => p.id == 'p5').isCancelled, isTrue);
      expect(infra.queue.length, 0);
    });
  });
}
