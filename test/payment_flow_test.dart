// Prueba del caso de uso "registrar pago" sobre los repositorios mock.
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:inquilino_tolotec/providers/session_providers.dart';
import 'package:inquilino_tolotec/providers/data_providers.dart';
import 'package:inquilino_tolotec/providers/payment_actions.dart';
import 'package:inquilino_tolotec/providers/repository_providers.dart';

void main() {
  test('registrar pago baja el adeudo del vecino y genera recibo', () async {
    // Fuerza repos en memoria (sin Supabase) aunque el default sea producción.
    final container = ProviderContainer(
      overrides: [useSupabaseProvider.overrideWithValue(false)],
    );
    addTearDown(container.dispose);

    // Sesión = tesorero de ejemplo (mock).
    await container.read(sessionProvider.notifier).restore();

    final members = await container.read(membersProvider.future);
    final juan = members.firstWhere((m) => m.name.contains('Juan'));
    expect(juan.monthsPastDue, 2, reason: 'estado inicial del seed');

    final receipt = await container.read(registerPaymentProvider).call(
          member: juan,
          amount: 150,
        );

    expect(receipt.issuedByAdminId, isNotEmpty);
    expect(receipt.paymentId, isNotEmpty);

    final after = await container.read(membersProvider.future);
    final juanAfter = after.firstWhere((m) => m.id == juan.id);
    expect(juanAfter.monthsPastDue, 1, reason: 'el pago cubre un periodo');
  });
}
