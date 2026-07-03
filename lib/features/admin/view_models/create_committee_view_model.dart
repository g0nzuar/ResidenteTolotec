import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ids.dart';
import '../../../models/committee.dart';
import '../../../models/enums.dart';
import '../../../providers/data_providers.dart';
import '../../../providers/repository_providers.dart';
import '../../../providers/session_providers.dart';

enum CreateCommitteeStatus { validationError, created, failed }

class CreateCommitteeResult {
  const CreateCommitteeResult(this.status, {this.message});
  final CreateCommitteeStatus status;
  final String? message;
}

/// Estado del formulario de crear comité (selecciones no textuales).
class CreateCommitteeState {
  const CreateCommitteeState({
    this.state,
    this.frequency = BillingFrequency.monthly,
    this.submitting = false,
  });

  /// Estado de la república seleccionado (dropdown).
  final String? state;
  final BillingFrequency frequency;
  final bool submitting;

  CreateCommitteeState copyWith({
    Object? state = _sentinel,
    BillingFrequency? frequency,
    bool? submitting,
  }) =>
      CreateCommitteeState(
        state: state == _sentinel ? this.state : state as String?,
        frequency: frequency ?? this.frequency,
        submitting: submitting ?? this.submitting,
      );

  static const _sentinel = Object();
}

/// ViewModel de crear comité. Persiste el comité, lo deja como activo e invalida
/// las vistas dependientes. La View decide la navegación según `isOnboarding`.
class CreateCommitteeViewModel extends AutoDisposeNotifier<CreateCommitteeState> {
  @override
  CreateCommitteeState build() => const CreateCommitteeState();

  void setState(String? value) => state = state.copyWith(state: value);

  void setFrequency(BillingFrequency value) => state = state.copyWith(frequency: value);

  Future<CreateCommitteeResult> submit({
    required String name,
    required String rawTariff,
    required String location,
    required String municipality,
    required String locality,
  }) async {
    if (state.submitting) {
      return const CreateCommitteeResult(CreateCommitteeStatus.validationError,
          message: 'Ya se está creando el comité');
    }
    final tariff = double.tryParse(rawTariff);
    if (name.isEmpty || tariff == null || tariff <= 0) {
      return const CreateCommitteeResult(CreateCommitteeStatus.validationError,
          message: 'Escribe el nombre y una cuota válida');
    }

    state = state.copyWith(submitting: true);
    final user = ref.read(sessionProvider)!;
    final committee = Committee(
      id: newId(),
      name: name,
      adminId: user.id,
      tariffAmount: tariff,
      location: location.isEmpty ? null : location,
      state: state.state,
      municipality: municipality.isEmpty ? null : municipality,
      locality: locality.isEmpty ? null : locality,
      billingFrequency: state.frequency,
      createdAt: DateTime.now(),
    );
    try {
      await ref.read(committeeRepositoryProvider).create(committee);
      await ref.read(sessionProvider.notifier).setActiveCommittee(committee.id);
      ref.invalidate(myCommitteesProvider);
      ref.invalidate(activeCommitteeProvider);
      state = state.copyWith(submitting: false);
      return const CreateCommitteeResult(CreateCommitteeStatus.created);
    } catch (e) {
      state = state.copyWith(submitting: false);
      return CreateCommitteeResult(CreateCommitteeStatus.failed,
          message: 'No se pudo crear el comité: $e');
    }
  }
}

final createCommitteeViewModelProvider =
    AutoDisposeNotifierProvider<CreateCommitteeViewModel, CreateCommitteeState>(
  CreateCommitteeViewModel.new,
);
