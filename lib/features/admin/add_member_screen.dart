import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/phone_field.dart';
import 'view_models/add_member_view_model.dart';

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

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final result = await ref.read(addMemberViewModelProvider.notifier).submit(
          name: _name.text.trim(),
          email: _email.text.trim(),
          rawPhone: _phone.text.trim(),
          address: _address.text.trim(),
        );
    if (!mounted) return;

    switch (result.status) {
      case AddMemberStatus.validationError:
      case AddMemberStatus.accountFailed:
        _snack(result.message ?? 'No se pudo agregar');
      case AddMemberStatus.savedNoAccount:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Residente agregado')),
        );
        Navigator.of(context).pop();
      case AddMemberStatus.accountCreated:
        final invite = result.invite!;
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
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(addMemberViewModelProvider);
    final vm = ref.read(addMemberViewModelProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Agregar residente')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _Label('Nombre del residente'),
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
                value: state.withAccount,
                onChanged: vm.setWithAccount,
                title: const Text('Crear perfil de app'),
                subtitle: const Text(
                  'Le crea acceso a la app para ver sus pagos, recibos y avisos, y recibir '
                  'su ficha por correo y WhatsApp. Si el residente no tiene teléfono y solo paga '
                  'en efectivo, déjalo apagado (puedes darle cuenta después).',
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _Label(state.withAccount ? 'Correo (obligatorio)' : 'Correo (opcional)'),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'correo@ejemplo.com'),
          ),
          const SizedBox(height: 16),
          _Label(state.withAccount ? 'Teléfono / WhatsApp (obligatorio)' : 'Teléfono / WhatsApp (opcional)'),
          PhoneField(
            controller: _phone,
            dialCode: state.dial,
            onDialCodeChanged: vm.setDial,
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: state.submitting ? null : _save,
            icon: state.submitting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.person_add_alt_1),
            label: Text(state.submitting ? 'Guardando...' : 'Guardar residente'),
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
