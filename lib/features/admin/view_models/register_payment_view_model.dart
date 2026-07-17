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
    required this.frequency,
    this.oneOff = false,
    this.method = 'cash',
    this.submitting = false,
  });

  /// Monto a cobrar (prellenado con la cuota del residente; editable).
  final double amount;

  /// Periodicidad que ETIQUETA este cobro (prellenada con la del residente).
  /// Solo describe el pago: cambiarla aquí NO reconfigura la cuota del residente.
  final BillingFrequency frequency;

  /// PAGO ÚNICO: cobro fuera del ciclo de renta (depósito, penalización, cuota
  /// extra). No baja el adeudo ni recorre el próximo vencimiento.
  final bool oneOff;

  /// `code` de una fila de `payment_methods` (catálogo del Superadmin).
  final String method;

  /// `true` mientras se guarda el pago (deshabilita el botón).
  final bool submitting;

  RegisterPaymentState copyWith({
    double? amount,
    BillingFrequency? frequency,
    bool? oneOff,
    String? method,
    bool? submitting,
  }) =>
      RegisterPaymentState(
        amount: amount ?? this.amount,
        frequency: frequency ?? this.frequency,
        oneOff: oneOff ?? this.oneOff,
        method: method ?? this.method,
        submitting: submitting ?? this.submitting,
      );
}

/// ViewModel del formulario de registrar pago (family por residente: el monto y
/// la periodicidad arrancan con SU cuota). Mantiene el estado editable fuera del
/// widget y ejecuta el caso de uso [RegisterPayment]. La navegación al recibo la
/// resuelve la View con el resultado; el error se relanza para que lo muestre.
class RegisterPaymentViewModel
    extends AutoDisposeFamilyNotifier<RegisterPaymentState, Member> {
  @override
  RegisterPaymentState build(Member member) {
    // Cuota del residente; si no tiene, cae a la tarifa legada del inmueble.
    final fallback = ref.read(activeCommitteeProvider).valueOrNull?.tariffAmount ?? 0;
    return RegisterPaymentState(
      amount: member.billingAmount ?? fallback,
      frequency: member.billingFrequency ?? BillingFrequency.monthly,
    );
  }

  void setAmount(double value) => state = state.copyWith(amount: value);

  void setMethod(String method) => state = state.copyWith(method: method);

  /// Elige la periodicidad que describe el cobro, o Pago Único ([frequency] null).
  void setFrequency(BillingFrequency? frequency) => state = frequency == null
      ? state.copyWith(oneOff: true)
      : state.copyWith(frequency: frequency, oneOff: false);

  /// Ejecuta el registro del pago y devuelve el recibo generado. Deja
  /// `submitting` en `true` mientras corre; lo revierte si falla (relanzando).
  Future<Receipt> submit({required Member member, String? concept, String? details}) async {
    if (state.submitting) throw StateError('Ya se está guardando el pago');
    state = state.copyWith(submitting: true);
    try {
      return await ref.read(registerPaymentProvider).call(
            member: member,
            amount: state.amount,
            method: state.method,
            concept: concept,
            isOneOff: state.oneOff,
            details: details,
          );
    } catch (_) {
      state = state.copyWith(submitting: false);
      rethrow;
    }
  }
}

/// Provider del ViewModel, family por residente. `autoDispose`: se recrea
/// (monto = cuota vigente del residente) cada vez que se abre la pantalla.
final registerPaymentViewModelProvider = AutoDisposeNotifierProvider.family<
    RegisterPaymentViewModel, RegisterPaymentState, Member>(
  RegisterPaymentViewModel.new,
);
