import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ids.dart';
import '../../../core/pdf/pdf_service.dart';
import '../../../core/share_service.dart';
import '../../../core/validators.dart';
import '../../../core/widgets/phone_field.dart';
import '../../../data/repositories/repositories.dart';
import '../../../models/member.dart';
import '../../../providers/data_providers.dart';
import '../../../providers/repository_providers.dart';
import '../../../providers/session_providers.dart';

/// Resultado de intentar dar de alta un vecino. La View lo traduce a mensaje +
/// navegación; toda la lógica vive en el ViewModel (testeable sin widget).
enum AddMemberStatus {
  /// Faltan/están mal los datos: [AddMemberResult.message] tiene el detalle.
  validationError,

  /// Se guardó en el padrón sin crear cuenta de app.
  savedNoAccount,

  /// Se guardó y se creó/vinculó la cuenta ([AddMemberResult.invite] con detalle).
  accountCreated,

  /// Se guardó en el padrón pero falló la creación de la cuenta.
  accountFailed,
}

class AddMemberResult {
  const AddMemberResult(this.status, {this.message, this.invite});
  final AddMemberStatus status;
  final String? message;
  final InviteAccountResult? invite;
}

/// Estado del formulario de alta de vecino (fuera del widget).
class AddMemberState {
  const AddMemberState({
    this.withAccount = false,
    this.dial = kDefaultDialCode,
    this.submitting = false,
  });

  /// `true` = además de la ficha del padrón, crea acceso a la app.
  final bool withAccount;

  /// Lada del teléfono seleccionada.
  final String dial;
  final bool submitting;

  AddMemberState copyWith({bool? withAccount, String? dial, bool? submitting}) =>
      AddMemberState(
        withAccount: withAccount ?? this.withAccount,
        dial: dial ?? this.dial,
        submitting: submitting ?? this.submitting,
      );
}

/// ViewModel de "agregar vecino". Valida, guarda la ficha del padrón y, si se
/// pidió cuenta, la crea (Edge Function) + comparte la ficha por WhatsApp. La
/// View solo pinta el formulario y reacciona al [AddMemberResult].
class AddMemberViewModel extends AutoDisposeNotifier<AddMemberState> {
  @override
  AddMemberState build() => const AddMemberState();

  void setWithAccount(bool value) => state = state.copyWith(withAccount: value);

  void setDial(String dial) => state = state.copyWith(dial: dial);

  String? _validate({
    required String name,
    required String email,
    required String rawPhone,
    required String address,
  }) {
    if (name.isEmpty) return 'Escribe el nombre del residente';
    if (address.isEmpty) return 'La dirección es obligatoria';
    // Correo/teléfono opcionales sin cuenta; obligatorios con cuenta. Si se
    // escriben, deben ser válidos.
    final emailErr = Validators.emailError(email, required: state.withAccount);
    if (emailErr != null) return emailErr;
    final phoneErr = Validators.phoneError(rawPhone, required: state.withAccount);
    if (phoneErr != null) return phoneErr;
    return null;
  }

  Future<AddMemberResult> submit({
    required String name,
    required String email,
    required String rawPhone,
    required String address,
  }) async {
    if (state.submitting) {
      return const AddMemberResult(AddMemberStatus.validationError,
          message: 'Ya se está guardando el residente');
    }
    final err = _validate(name: name, email: email, rawPhone: rawPhone, address: address);
    if (err != null) {
      return AddMemberResult(AddMemberStatus.validationError, message: err);
    }
    final committeeId = ref.read(activeCommitteeIdProvider);
    if (committeeId == null) {
      return const AddMemberResult(AddMemberStatus.validationError,
          message: 'No hay un inmueble activo');
    }

    state = state.copyWith(submitting: true);
    final phone = rawPhone.isEmpty ? '' : composeInternationalPhone(state.dial, rawPhone);

    // 1) Ficha del padrón (siempre).
    try {
      final current = ref.read(membersProvider).valueOrNull ?? const [];
      final nextNumber = current.isEmpty
          ? 1
          : (current.map((m) => m.serviceNumber).reduce((a, b) => a > b ? a : b) + 1);
      await ref.read(memberRepositoryProvider).add(Member(
            id: newId(),
            committeeId: committeeId,
            name: name,
            serviceNumber: nextNumber,
            email: email.isEmpty ? null : email,
            phone: phone.isEmpty ? null : phone,
            address: address,
            dateJoined: DateTime.now(),
          ));
      ref.invalidate(membersProvider);
    } catch (e) {
      state = state.copyWith(submitting: false);
      return AddMemberResult(AddMemberStatus.accountFailed, message: 'No se pudo agregar: $e');
    }

    // 2) Sin cuenta: listo.
    if (!state.withAccount) {
      state = state.copyWith(submitting: false);
      return const AddMemberResult(AddMemberStatus.savedNoAccount);
    }

    // 3) Con cuenta: crear acceso (Edge Function).
    InviteAccountResult invite;
    try {
      invite = await ref.read(authRepositoryProvider).inviteMemberAccount(
            committeeId: committeeId,
            name: name,
            email: email,
          );
    } catch (e) {
      state = state.copyWith(submitting: false);
      return AddMemberResult(AddMemberStatus.accountFailed,
          message: 'El residente se guardó, pero no se pudo crear su cuenta: $e');
    }

    // 4) Ficha de acceso por WhatsApp (imagen).
    try {
      final committee = ref.read(activeCommitteeProvider).valueOrNull;
      final bytes = await PdfService.buildAccountCard(
        name: name,
        committeeName: committee?.name ?? '',
        email: email,
        tempPassword: invite.tempPassword,
        phone: phone,
      );
      await ShareService.sharePdfAsImage(
        bytes,
        filename: 'ficha-$name',
        caption: 'Hola $name, esta es tu ficha de acceso a la app El Agua. '
            'Entra con tu correo y la contraseña temporal de la imagen.',
      );
    } catch (e) {
      state = state.copyWith(submitting: false);
      return AddMemberResult(AddMemberStatus.accountFailed, message: 'No se pudo agregar: $e');
    }

    state = state.copyWith(submitting: false);
    return AddMemberResult(AddMemberStatus.accountCreated, invite: invite);
  }
}

final addMemberViewModelProvider =
    AutoDisposeNotifierProvider<AddMemberViewModel, AddMemberState>(
  AddMemberViewModel.new,
);
