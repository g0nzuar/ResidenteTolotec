// Pruebas de los ViewModels de escritura, sobre los repositorios mock. Verifican
// que la lógica de presentación (validación + orquestación) es testeable SIN
// construir el widget — el beneficio central de extraerla del View.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:inquilino_tolotec/models/enums.dart';
import 'package:inquilino_tolotec/providers/data_providers.dart';
import 'package:inquilino_tolotec/providers/repository_providers.dart';
import 'package:inquilino_tolotec/providers/session_providers.dart';

import 'package:inquilino_tolotec/features/admin/view_models/add_member_view_model.dart';
import 'package:inquilino_tolotec/features/admin/view_models/edit_member_view_model.dart';
import 'package:inquilino_tolotec/features/admin/view_models/create_committee_view_model.dart';
import 'package:inquilino_tolotec/features/admin/view_models/register_payment_view_model.dart';
import 'package:inquilino_tolotec/features/admin/view_models/billing_view_model.dart';

/// Contenedor con repos en memoria y la sesión demo cargada. Fija el inmueble
/// activo a `c-1` para aislar cada test: el `MockStore` es un singleton que se
/// comparte en el archivo y `setActiveCommittee` ahora persiste (otro test que
/// crea un inmueble dejaría activo ese, vacío).
Future<ProviderContainer> _bootstrap() async {
  final container = ProviderContainer(
    overrides: [useSupabaseProvider.overrideWithValue(false)],
  );
  await container.read(sessionProvider.notifier).restore();
  await container.read(sessionProvider.notifier).setActiveCommittee('c-1');
  return container;
}

void main() {
  group('AddMemberViewModel', () {
    test('valida nombre y dirección obligatorios', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepAlive = c.listen(addMemberViewModelProvider, (_, _) {});
      addTearDown(keepAlive.close);
      final vm = c.read(addMemberViewModelProvider.notifier);

      final sinNombre = await vm.submit(name: '', email: '', rawPhone: '', address: 'Calle 1');
      expect(sinNombre.status, AddMemberStatus.validationError);

      final sinDireccion = await vm.submit(name: 'Ana', email: '', rawPhone: '', address: '');
      expect(sinDireccion.status, AddMemberStatus.validationError);
    });

    test('sin cuenta: guarda la ficha en el padrón', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepMembers = c.listen(membersProvider, (_, _) {});
      addTearDown(keepMembers.close);
      final before = await c.read(membersProvider.future);

      final keepVm = c.listen(addMemberViewModelProvider, (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(addMemberViewModelProvider.notifier);

      final result =
          await vm.submit(name: 'Vecino Nuevo', email: '', rawPhone: '', address: 'Calle 2');
      expect(result.status, AddMemberStatus.savedNoAccount);

      final after = await c.read(membersProvider.future);
      expect(after.length, before.length + 1);
      expect(after.any((m) => m.name == 'Vecino Nuevo'), isTrue);
    });
  });

  group('EditMemberViewModel', () {
    test('guarda el nuevo nombre del vecino', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepMembers = c.listen(membersProvider, (_, _) {});
      addTearDown(keepMembers.close);
      final member = (await c.read(membersProvider.future)).first;

      final keepVm = c.listen(editMemberViewModelProvider(member), (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(editMemberViewModelProvider(member).notifier);

      final result = await vm.submit(
        name: 'Nombre Editado',
        address: member.address ?? 'Calle 3',
        email: '',
        rawPhone: '',
      );
      expect(result.status, EditMemberStatus.saved);

      final after = await c.read(membersProvider.future);
      expect(after.firstWhere((m) => m.id == member.id).name, 'Nombre Editado');
    });
  });

  group('CreateCommitteeViewModel', () {
    test('valida el nombre del inmueble', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepVm = c.listen(createCommitteeViewModelProvider, (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(createCommitteeViewModelProvider.notifier);

      final sinNombre = await vm.submit(name: '', location: '', municipality: '', locality: '');
      expect(sinNombre.status, CreateCommitteeStatus.validationError);
    });

    test('crea el inmueble con datos válidos (la cuota va por residente)', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepVm = c.listen(createCommitteeViewModelProvider, (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(createCommitteeViewModelProvider.notifier);

      final result = await vm.submit(
        name: 'Departamentos de Prueba',
        location: '',
        municipality: '',
        locality: '',
      );
      expect(result.status, CreateCommitteeStatus.created);
    });
  });

  group('RegisterPaymentViewModel', () {
    test('setAmount/setMethod actualizan el estado y submit genera recibo', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepMembers = c.listen(membersProvider, (_, _) {});
      addTearDown(keepMembers.close);
      final juan = (await c.read(membersProvider.future)).firstWhere((m) => m.name.contains('Juan'));

      final keepVm = c.listen(registerPaymentViewModelProvider(juan), (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(registerPaymentViewModelProvider(juan).notifier);

      vm.setAmount(150);
      vm.setMethod('transfer');
      final state = c.read(registerPaymentViewModelProvider(juan));
      expect(state.amount, 150);
      expect(state.method, 'transfer');

      final receipt = await vm.submit(member: juan);
      expect(receipt.paymentId, isNotEmpty);

      final after = await c.read(membersProvider.future);
      expect(after.firstWhere((m) => m.id == juan.id).monthsPastDue, juan.monthsPastDue - 1);
    });

    test('Pago Único: no baja el adeudo del residente y el recibo lleva el concepto', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepMembers = c.listen(membersProvider, (_, _) {});
      addTearDown(keepMembers.close);
      final juan = (await c.read(membersProvider.future)).firstWhere((m) => m.name.contains('Juan'));

      final keepVm = c.listen(registerPaymentViewModelProvider(juan), (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(registerPaymentViewModelProvider(juan).notifier);

      vm.setFrequency(null); // Pago único (depósito, penalización...)
      expect(c.read(registerPaymentViewModelProvider(juan)).oneOff, isTrue);

      final receipt = await vm.submit(member: juan, concept: 'Depósito en garantía');
      expect(receipt.description, 'Depósito en garantía');

      // El adeudo de renta NO cambia con un pago único.
      final after = await c.read(membersProvider.future);
      expect(after.firstWhere((m) => m.id == juan.id).monthsPastDue, juan.monthsPastDue);
    });
  });

  group('ChangeBilling (cuota por residente)', () {
    test('rechaza monto inválido y fin antes del primer vencimiento', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final member = (await c.read(membersProvider.future)).first;
      final change = c.read(changeBillingProvider);

      final bad = await change.call(
        member: member,
        rawAmount: 'abc',
        frequency: BillingFrequency.monthly,
        nextDueDate: DateTime(2026, 8, 1),
      );
      expect(bad, ChangeBillingResult.invalidAmount);

      final endBad = await change.call(
        member: member,
        rawAmount: '1200',
        frequency: BillingFrequency.monthly,
        nextDueDate: DateTime(2026, 8, 1),
        endDate: DateTime(2026, 7, 1),
      );
      expect(endBad, ChangeBillingResult.endBeforeStart);
    });

    test('guarda la cuota y la registra en el historial del residente', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepMembers = c.listen(membersProvider, (_, _) {});
      addTearDown(keepMembers.close);
      final member = (await c.read(membersProvider.future)).first;

      final result = await c.read(changeBillingProvider).call(
            member: member,
            rawAmount: '1500',
            frequency: BillingFrequency.monthly,
            nextDueDate: DateTime(2026, 8, 5),
          );
      expect(result, ChangeBillingResult.ok);

      final after = (await c.read(membersProvider.future)).firstWhere((m) => m.id == member.id);
      expect(after.billingAmount, 1500);
      expect(after.billingFrequency, BillingFrequency.monthly);
      expect(after.hasBilling, isTrue);

      final history = await c.read(memberBillingHistoryProvider(member.id).future);
      expect(history.length, 1);
      expect(history.first.memberId, member.id);
      expect(history.first.newAmount, 1500);
    });
  });
}
