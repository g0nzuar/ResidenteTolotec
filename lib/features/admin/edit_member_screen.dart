import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/phone_field.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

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
  late final _phone = TextEditingController();
  late String _dial;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final split = splitInternationalPhone(widget.member.phone);
    _dial = split.dialCode;
    _phone.text = split.localNumber;
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return _snack('Escribe el nombre del vecino');
    if (_address.text.trim().isEmpty) return _snack('La dirección es obligatoria');
    final emailErr = Validators.emailError(_email.text, required: false);
    if (emailErr != null) return _snack(emailErr);
    final phoneErr = Validators.phoneError(_phone.text, required: false);
    if (phoneErr != null) return _snack(phoneErr);

    setState(() => _saving = true);
    final phone = _phone.text.trim().isEmpty ? null : composeInternationalPhone(_dial, _phone.text);
    try {
      await ref.read(memberRepositoryProvider).update(widget.member.copyWith(
            name: _name.text.trim(),
            address: _address.text.trim(),
            email: _email.text.trim().isEmpty ? null : _email.text.trim(),
            phone: phone,
          ));
      ref.invalidate(membersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos del vecino actualizados')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('No se pudo guardar: $e');
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar vecino')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const _Label('Nombre del vecino'),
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
            dialCode: _dial,
            onDialCodeChanged: (d) => setState(() => _dial = d),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Guardando...' : 'Guardar cambios'),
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
