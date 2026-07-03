// Pruebas de los ViewModels de escritura, sobre los repositorios mock. Verifican
// que la lógica de presentación (validación + orquestación) es testeable SIN
// construir el widget — el beneficio central de extraerla del View.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aguaadmin/models/enums.dart';
import 'package:aguaadmin/providers/data_providers.dart';
import 'package:aguaadmin/providers/repository_providers.dart';
import 'package:aguaadmin/providers/session_providers.dart';

import 'package:aguaadmin/features/admin/view_models/add_member_view_model.dart';
import 'package:aguaadmin/features/admin/view_models/edit_member_view_model.dart';
import 'package:aguaadmin/features/admin/view_models/create_committee_view_model.dart';
import 'package:aguaadmin/features/admin/view_models/register_payment_view_model.dart';

/// Contenedor con repos en memoria y la sesión del tesorero de ejemplo cargada.
Future<ProviderContainer> _bootstrap() async {
  final container = ProviderContainer(
    overrides: [useSupabaseProvider.overrideWithValue(false)],
  );
  await container.read(sessionProvider.notifier).restore();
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
    test('valida nombre y cuota', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepVm = c.listen(createCommitteeViewModelProvider, (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(createCommitteeViewModelProvider.notifier);

      final sinNombre = await vm.submit(
          name: '', rawTariff: '150', location: '', municipality: '', locality: '');
      expect(sinNombre.status, CreateCommitteeStatus.validationError);

      final cuotaInvalida = await vm.submit(
          name: 'Comité X', rawTariff: 'abc', location: '', municipality: '', locality: '');
      expect(cuotaInvalida.status, CreateCommitteeStatus.validationError);
    });

    test('crea el comité con datos válidos', () async {
      final c = await _bootstrap();
      addTearDown(c.dispose);
      final keepVm = c.listen(createCommitteeViewModelProvider, (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(createCommitteeViewModelProvider.notifier);

      final result = await vm.submit(
        name: 'Comité de Prueba',
        rawTariff: '200',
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

      final keepVm = c.listen(registerPaymentViewModelProvider, (_, _) {});
      addTearDown(keepVm.close);
      final vm = c.read(registerPaymentViewModelProvider.notifier);

      vm.setAmount(150);
      vm.setMethod(PaymentMethod.transfer);
      final state = c.read(registerPaymentViewModelProvider);
      expect(state.amount, 150);
      expect(state.method, PaymentMethod.transfer);

      final receipt = await vm.submit(member: juan);
      expect(receipt.paymentId, isNotEmpty);

      final after = await c.read(membersProvider.future);
      expect(after.firstWhere((m) => m.id == juan.id).monthsPastDue, juan.monthsPastDue - 1);
    });
  });
}
