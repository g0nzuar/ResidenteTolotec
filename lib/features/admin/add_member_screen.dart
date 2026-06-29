import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/share_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/phone_field.dart';
import '../../data/repositories/repositories.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Alta de vecino, en dos modalidades:
///  - SIN cuenta (efectivo): solo padrón. Dirección obligatoria; correo/teléfono
///    opcionales. Se puede vincular a una cuenta más adelante (por su correo).
///  - CON cuenta ("Crear perfil de app"): además se le crea acceso a la app y se
///    le envía correo + ficha por WhatsApp. Nombre, correo, teléfono y dirección
///    obligatorios.
class AddMemberScreen extends ConsumerStatefulWidget {
  const AddMemberScreen({super.key});

  @override
  ConsumerState<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends ConsumerState<AddMemberScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  String _dial = kDefaultDialCode;
  bool _withAccount = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Escribe el nombre del vecino';
    if (_address.text.trim().isEmpty) return 'La dirección es obligatoria';
    // El correo/teléfono son opcionales sin cuenta, pero si se escriben deben
    // ser válidos. Con cuenta, ambos son obligatorios.
    final emailErr = Validators.emailError(_email.text, required: _withAccount);
    if (emailErr != null) return emailErr;
    final phoneErr = Validators.phoneError(_phone.text, required: _withAccount);
    if (phoneErr != null) return phoneErr;
    return null;
  }

  Future<void> _save() async {
    final err = _validate();
    if (err != null) {
      _snack(err);
      return;
    }
    final committeeId = ref.read(activeCommitteeIdProvider);
    if (committeeId == null) return;
    setState(() => _saving = true);

    final email = _email.text.trim();
    final phone = _phone.text.trim().isEmpty ? '' : composeInternationalPhone(_dial, _phone.text);
    final name = _name.text.trim();
    final current = ref.read(membersProvider).valueOrNull ?? const [];
    final nextNumber = current.isEmpty
        ? 1
        : (current.map((m) => m.serviceNumber).reduce((a, b) => a > b ? a : b) + 1);

    try {
      // 1) Ficha del padrón (siempre).
      await ref.read(memberRepositoryProvider).add(Member(
            id: newId(),
            committeeId: committeeId,
            name: name,
            serviceNumber: nextNumber,
            email: email.isEmpty ? null : email,
            phone: phone.isEmpty ? null : phone,
            address: _address.text.trim(),
            dateJoined: DateTime.now(),
          ));
      ref.invalidate(membersProvider);

      // 2) Si lleva cuenta: crear acceso (Edge Function) + ficha por WhatsApp.
      if (_withAccount) {
        final committee = ref.read(activeCommitteeProvider).valueOrNull;
        InviteAccountResult invite;
        try {
          invite = await ref.read(authRepositoryProvider).inviteMemberAccount(
                committeeId: committeeId,
                name: name,
                email: email,
              );
        } catch (e) {
          if (!mounted) return;
          setState(() => _saving = false);
          _snack('El vecino se guardó, pero no se pudo crear su cuenta: $e');
          return;
        }
        final bytes = await PdfService.buildAccountCard(
          name: name,
          committeeName: committee?.name ?? '',
          email: email,
          tempPassword: invite.tempPassword,
          phone: phone,
        );
        // La ficha se manda como IMAGEN por WhatsApp.
        await ShareService.sharePdfAsImage(
          bytes,
          filename: 'ficha-$name',
          caption: 'Hola $name, esta es tu ficha de acceso a la app El Agua. '
              'Entra con tu correo y la contraseña temporal de la imagen.',
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(invite.alreadyExisted
                ? 'Ese correo ya tenía cuenta: se vinculó al padrón.'
                : invite.emailed
                    ? 'Cuenta creada. Correo de acceso enviado ✓ y ficha lista para WhatsApp.'
                    : 'Cuenta creada. No se pudo enviar el correo; comparte la ficha por WhatsApp.'),
            duration: const Duration(seconds: 5),
          ),
        );
        Navigator.of(context).pop();
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vecino agregado')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('No se pudo agregar: $e');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Agregar vecino')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _Label('Nombre del vecino'),
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Nombre completo')),
          const SizedBox(height: 16),
          const _Label('Dirección'),
          TextField(controller: _address, decoration: const InputDecoration(hintText: 'Calle y número, colonia')),
          const SizedBox(height: 16),

          // Switch: crear perfil de app.
          Card(
            color: theme.colorScheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: SwitchListTile(
                value: _withAccount,
                onChanged: (v) => setState(() => _withAccount = v),
                title: const Text('Crear perfil de app'),
                subtitle: const Text(
                  'Le crea acceso a la app para ver sus pagos, recibos y avisos, y recibir '
                  'su ficha por correo y WhatsApp. Si el vecino no tiene teléfono y solo paga '
                  'en efectivo, déjalo apagado (puedes darle cuenta después).',
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _Label(_withAccount ? 'Correo (obligatorio)' : 'Correo (opcional)'),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'correo@ejemplo.com'),
          ),
          const SizedBox(height: 16),
          _Label(_withAccount ? 'Teléfono / WhatsApp (obligatorio)' : 'Teléfono / WhatsApp (opcional)'),
          PhoneField(
            controller: _phone,
            dialCode: _dial,
            onDialCodeChanged: (d) => setState(() => _dial = d),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.person_add_alt_1),
            label: Text(_saving ? 'Guardando...' : 'Guardar vecino'),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      );
}
