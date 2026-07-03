import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/enums.dart';
import '../../../models/member.dart';
import '../../../models/receipt.dart';
import '../../../providers/payment_actions.dart';
import '../../../providers/session_providers.dart';

/// Estado inmutable del formulario "registrar pago".
///
/// Vive en el [RegisterPaymentViewModel], no en el widget, para separar el
/// estado de presentación de la View (MVVM). Ver ANALISIS_ARQUITECTURA_MVP.md §2.
class RegisterPaymentState {
  const RegisterPaymentState({
    required this.amount,
    this.method = PaymentMethod.cash,
    this.submitting = false,
  });

  /// Monto a cobrar (prellenado con la tarifa; editable con "Cambiar monto").
  final double amount;
  final PaymentMethod method;

  /// `true` mientras se guarda el pago (deshabilita el botón).
  final bool submitting;

  RegisterPaymentState copyWith({
    double? amount,
    PaymentMethod? method,
    bool? submitting,
  }) =>
      RegisterPaymentState(
        amount: amount ?? this.amount,
        method: method ?? this.method,
        submitting: submitting ?? this.submitting,
      );
}

/// ViewModel del formulario de registrar pago. Mantiene el estado editable
/// (monto, forma de pago, guardando) fuera del widget y ejecuta el caso de uso
/// [RegisterPayment]. La navegación al recibo la resuelve la View con el
/// resultado; el error se relanza para que la View lo muestre.
class RegisterPaymentViewModel extends AutoDisposeNotifier<RegisterPaymentState> {
  @override
  RegisterPaymentState build() {
    final tariff = ref.read(activeCommitteeProvider).valueOrNull?.tariffAmount ?? 0;
    return RegisterPaymentState(amount: tariff);
  }

  void setAmount(double value) => state = state.copyWith(amount: value);

  void setMethod(PaymentMethod method) => state = state.copyWith(method: method);

  /// Ejecuta el registro del pago y devuelve el recibo generado. Deja
  /// `submitting` en `true` mientras corre; lo revierte si falla (relanzando).
  Future<Receipt> submit({required Member member, String? details}) async {
    if (state.submitting) throw StateError('Ya se está guardando el pago');
    state = state.copyWith(submitting: true);
    try {
      return await ref.read(registerPaymentProvider).call(
            member: member,
            amount: state.amount,
            method: state.method,
            details: details,
          );
    } catch (_) {
      state = state.copyWith(submitting: false);
      rethrow;
    }
  }
}

/// Provider del ViewModel. `autoDispose`: se recrea (monto = tarifa vigente)
/// cada vez que se abre la pantalla de registrar pago.
final registerPaymentViewModelProvider =
    AutoDisposeNotifierProvider<RegisterPaymentViewModel, RegisterPaymentState>(
  RegisterPaymentViewModel.new,
);
