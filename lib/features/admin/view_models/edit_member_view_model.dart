import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/validators.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../models/member.dart';
import '../../../providers/data_providers.dart';
import '../../../providers/repository_providers.dart';

enum EditMemberStatus { validationError, saved, failed }

class EditMemberResult {
  const EditMemberResult(this.status, {this.message});
  final EditMemberStatus status;
  final String? message;
}

/// Estado del formulario de editar vecino (fuera del widget).
class EditMemberState {
  const EditMemberState({required this.dial, this.submitting = false});
  final String dial;
  final bool submitting;

  EditMemberState copyWith({String? dial, bool? submitting}) =>
      EditMemberState(dial: dial ?? this.dial, submitting: submitting ?? this.submitting);
}

/// ViewModel de editar vecino, keyed por el [Member] que se edita. Valida y
/// persiste; la View traduce el [EditMemberResult] a mensaje + navegación.
class EditMemberViewModel extends AutoDisposeFamilyNotifier<EditMemberState, Member> {
  @override
  EditMemberState build(Member member) {
    return EditMemberState(dial: splitInternationalPhone(member.phone).dialCode);
  }

  void setDial(String dial) => state = state.copyWith(dial: dial);

  Future<EditMemberResult> submit({
    required String name,
    required String address,
    required String email,
    required String rawPhone,
  }) async {
    if (state.submitting) {
      return const EditMemberResult(EditMemberStatus.validationError,
          message: 'Ya se están guardando los cambios');
    }
    if (name.isEmpty) {
      return const EditMemberResult(EditMemberStatus.validationError,
          message: 'Escribe el nombre del residente');
    }
    if (address.isEmpty) {
      return const EditMemberResult(EditMemberStatus.validationError,
          message: 'La dirección es obligatoria');
    }
    final emailErr = Validators.emailError(email, required: false);
    if (emailErr != null) return EditMemberResult(EditMemberStatus.validationError, message: emailErr);
    final phoneErr = Validators.phoneError(rawPhone, required: false);
    if (phoneErr != null) return EditMemberResult(EditMemberStatus.validationError, message: phoneErr);

    state = state.copyWith(submitting: true);
    final phone = rawPhone.isEmpty ? null : composeInternationalPhone(state.dial, rawPhone);
    try {
      await ref.read(memberRepositoryProvider).update(arg.copyWith(
            name: name,
            address: address,
            email: email.isEmpty ? null : email,
            phone: phone,
          ));
      ref.invalidate(membersProvider);
      state = state.copyWith(submitting: false);
      return const EditMemberResult(EditMemberStatus.saved);
    } catch (e) {
      state = state.copyWith(submitting: false);
      return EditMemberResult(EditMemberStatus.failed, message: 'No se pudo guardar: $e');
    }
  }
}

final editMemberViewModelProvider =
    NotifierProvider.autoDispose.family<EditMemberViewModel, EditMemberState, Member>(
  EditMemberViewModel.new,
);
