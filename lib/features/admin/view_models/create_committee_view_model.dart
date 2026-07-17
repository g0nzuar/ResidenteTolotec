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

/// Estado del formulario de crear inmueble (selecciones no textuales).
class CreateCommitteeState {
  const CreateCommitteeState({
    this.state,
    this.submitting = false,
    this.propertyKind = PropertyKind.rental,
  });

  /// Estado de la república seleccionado (dropdown).
  final String? state;
  final bool submitting;

  /// Rentas vs. residencial: define el vocabulario que verá este inmueble.
  final PropertyKind propertyKind;

  CreateCommitteeState copyWith({
    Object? state = _sentinel,
    bool? submitting,
    PropertyKind? propertyKind,
  }) =>
      CreateCommitteeState(
        state: state == _sentinel ? this.state : state as String?,
        submitting: submitting ?? this.submitting,
        propertyKind: propertyKind ?? this.propertyKind,
      );

  static const _sentinel = Object();
}

/// ViewModel de crear comité. Persiste el comité, lo deja como activo e invalida
/// las vistas dependientes. La View decide la navegación según `isOnboarding`.
class CreateCommitteeViewModel extends AutoDisposeNotifier<CreateCommitteeState> {
  @override
  CreateCommitteeState build() => const CreateCommitteeState();

  void setState(String? value) => state = state.copyWith(state: value);

  void setPropertyKind(PropertyKind value) => state = state.copyWith(propertyKind: value);

  Future<CreateCommitteeResult> submit({
    required String name,
    required String location,
    required String municipality,
    required String locality,
  }) async {
    if (state.submitting) {
      return const CreateCommitteeResult(CreateCommitteeStatus.validationError,
          message: 'Ya se está creando el inmueble');
    }
    if (name.isEmpty) {
      return const CreateCommitteeResult(CreateCommitteeStatus.validationError,
          message: 'Escribe el nombre del inmueble');
    }

    state = state.copyWith(submitting: true);
    final user = ref.read(sessionProvider)!;
    // La cuota es POR HABITANTE (se fija en la ficha de cada uno), no a nivel
    // inmueble. `tariffAmount` es NOT NULL en la BD, así que va en 0 (sin uso).
    final committee = Committee(
      id: newId(),
      name: name,
      adminId: user.id,
      tariffAmount: 0,
      location: location.isEmpty ? null : location,
      state: state.state,
      municipality: municipality.isEmpty ? null : municipality,
      locality: locality.isEmpty ? null : locality,
      createdAt: DateTime.now(),
      propertyKind: state.propertyKind,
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
          message: 'No se pudo crear el inmueble: $e');
    }
  }
}

final createCommitteeViewModelProvider =
    AutoDisposeNotifierProvider<CreateCommitteeViewModel, CreateCommitteeState>(
  CreateCommitteeViewModel.new,
);
