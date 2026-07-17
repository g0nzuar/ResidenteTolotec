import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/phone_field.dart';
import '../../models/member.dart';
import 'view_models/edit_member_view_model.dart';

/// Editar los datos de un vecino del padrón (tesorero o vocal). El número de toma
/// no se edita aquí (es su identificador visible).
class EditMemberScreen extends ConsumerStatefulWidget {
  const EditMemberScreen({super.key, required this.member});
  final Member member;

  @override
  ConsumerState<EditMemberScreen> createState() => _EditMemberScreenState();
}

class _EditMemberScreenState extends ConsumerState<EditMemberScreen> {
  late final _name = TextEditingController(text: widget.member.name);
  late final _address = TextEditingController(text: widget.member.address ?? '');
  late final _email = TextEditingController(text: widget.member.email ?? '');
  late final _phone =
      TextEditingController(text: splitInternationalPhone(widget.member.phone).localNumber);

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final result = await ref.read(editMemberViewModelProvider(widget.member).notifier).submit(
          name: _name.text.trim(),
          address: _address.text.trim(),
          email: _email.text.trim(),
          rawPhone: _phone.text.trim(),
        );
    if (!mounted) return;
    switch (result.status) {
      case EditMemberStatus.validationError:
      case EditMemberStatus.failed:
        _snack(result.message ?? 'No se pudo guardar');
      case EditMemberStatus.saved:
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Datos del residente actualizados')));
        Navigator.of(context).pop();
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editMemberViewModelProvider(widget.member));
    final vm = ref.read(editMemberViewModelProvider(widget.member).notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Editar residente')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _Label('Nombre del residente'),
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Nombre completo')),
          const SizedBox(height: 16),
          const _Label('Dirección'),
          TextField(controller: _address, decoration: const InputDecoration(hintText: 'Calle y número, colonia')),
          const SizedBox(height: 16),
          const _Label('Correo (opcional)'),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'correo@ejemplo.com'),
          ),
          const SizedBox(height: 16),
          const _Label('Teléfono / WhatsApp (opcional)'),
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
                : const Icon(Icons.save_outlined),
            label: Text(state.submitting ? 'Guardando...' : 'Guardar cambios'),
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
