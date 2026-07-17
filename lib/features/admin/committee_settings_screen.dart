import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/image_util.dart';
import '../../core/mexico.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/phone_field.dart';
import '../../core/widgets/verification.dart';
import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Datos del comité (nombre, ubicación, cuenta para transferencias, contacto de
/// emergencia). La app no toca dinero: la cuenta es solo informativa para el
/// recibo/recordatorio.
class CommitteeSettingsScreen extends ConsumerStatefulWidget {
  const CommitteeSettingsScreen({super.key});

  @override
  ConsumerState<CommitteeSettingsScreen> createState() => _CommitteeSettingsScreenState();
}

class _CommitteeSettingsScreenState extends ConsumerState<CommitteeSettingsScreen> {
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _municipality = TextEditingController();
  final _locality = TextEditingController();
  final _bank = TextEditingController();
  final _emergency = TextEditingController();
  String? _state;
  String _emergencyDial = kDefaultDialCode;
  PropertyKind _propertyKind = PropertyKind.rental;
  bool _shareFinances = false;
  bool _loaded = false;
  bool _saving = false;

  static String _localFrom(String? phone) {
    final d = Validators.digits(phone ?? '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _municipality.dispose();
    _locality.dispose();
    _bank.dispose();
    _emergency.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final committee = ref.read(activeCommitteeProvider).valueOrNull;
    if (committee == null) return;
    final phoneErr = Validators.phoneError(_emergency.text, required: false);
    if (phoneErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(phoneErr)));
      return;
    }
    final emergency =
        _emergency.text.trim().isEmpty ? '' : composeInternationalPhone(_emergencyDial, _emergency.text);
    setState(() => _saving = true);
    await ref.read(committeeRepositoryProvider).update(
          committee.copyWith(
            name: _name.text.trim().isEmpty ? committee.name : _name.text.trim(),
            location: _location.text.trim(),
            state: _state,
            municipality: _municipality.text.trim(),
            locality: _locality.text.trim(),
            bankAccount: _bank.text.trim(),
            emergencyContact: emergency,
            propertyKind: _propertyKind,
            shareFinances: _propertyKind == PropertyKind.residential && _shareFinances,
          ),
        );
    ref.invalidate(activeCommitteeProvider);
    ref.invalidate(myCommitteesProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Datos del inmueble guardados')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    if (committee != null && !_loaded) {
      _name.text = committee.name;
      _location.text = committee.location ?? '';
      _state = committee.state;
      _municipality.text = committee.municipality ?? '';
      _locality.text = committee.locality ?? '';
      _bank.text = committee.bankAccount ?? '';
      _emergency.text = _localFrom(committee.emergencyContact);
      _propertyKind = committee.propertyKind;
      _shareFinances = committee.shareFinances;
      _loaded = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Datos del inmueble')),
      body: committee == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (committee.isVerified)
                  const Align(alignment: Alignment.centerLeft, child: VerifiedChip(label: 'Inmueble verificado'))
                else
                  const UnverifiedBanner(text: kUnverifiedCommitteeText),
                const SizedBox(height: 12),
                _Label('Nombre del inmueble'),
                TextField(controller: _name, decoration: const InputDecoration(hintText: 'Ej. Departamentos Reforma')),
                const SizedBox(height: 16),
                _Label('Tipo de inmueble'),
                SegmentedButton<PropertyKind>(
                  segments: const [
                    ButtonSegment(
                        value: PropertyKind.rental, label: Text('Renta'), icon: Icon(Icons.key_outlined)),
                    ButtonSegment(
                        value: PropertyKind.residential,
                        label: Text('Residencial'),
                        icon: Icon(Icons.apartment_outlined)),
                  ],
                  selected: {_propertyKind},
                  onSelectionChanged: (s) => setState(() => _propertyKind = s.first),
                ),
                if (_propertyKind == PropertyKind.residential) ...[
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Compartir resumen de gastos con los vecinos'),
                    subtitle: const Text(
                        'Los vecinos verán cuánto se recaudó y en qué se gastó su cuota, sin ver pagos de otros vecinos.'),
                    value: _shareFinances,
                    onChanged: (v) => setState(() => _shareFinances = v),
                  ),
                ],
                const SizedBox(height: 16),
                _Label('Estado'),
                DropdownButtonFormField<String>(
                  initialValue: _state,
                  isExpanded: true,
                  decoration: const InputDecoration(hintText: 'Elige tu estado'),
                  items: [for (final s in mexicanStates) DropdownMenuItem(value: s, child: Text(s))],
                  onChanged: (v) => setState(() => _state = v),
                ),
                const SizedBox(height: 16),
                _Label('Municipio'),
                TextField(controller: _municipality, decoration: const InputDecoration(hintText: 'Ej. Toluca')),
                const SizedBox(height: 16),
                _Label('Localidad / Colonia'),
                TextField(controller: _locality, decoration: const InputDecoration(hintText: 'Ej. La Esperanza')),
                const SizedBox(height: 16),
                _Label('Referencia adicional (opcional)'),
                TextField(controller: _location, decoration: const InputDecoration(hintText: 'Calle, manzana, etc.')),
                const SizedBox(height: 16),
                _Label('Cuenta para transferencias (informativa)'),
                TextField(controller: _bank, decoration: const InputDecoration(hintText: 'CLABE o número de cuenta')),
                const SizedBox(height: 16),
                _Label('Contacto de emergencia (teléfono del responsable)'),
                PhoneField(
                  controller: _emergency,
                  dialCode: _emergencyDial,
                  onDialCodeChanged: (d) => setState(() => _emergencyDial = d),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Guardando...' : 'Guardar cambios'),
                ),
              ],
            ),
    );
  }
}

/// Mis datos (perfil del usuario en sesión).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  bool _uploadingPhoto = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _uploadingPhoto = true);
    try {
      // Reduce a 512x512 JPEG ~85% antes de subir (ahorra espacio en Storage).
      final raw = await picked.readAsBytes();
      final bytes = ImageUtil.compressAvatar(raw);
      await ref.read(sessionProvider.notifier).uploadAvatar(bytes: bytes, fileExt: 'jpg');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto actualizada')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo subir la foto: $e')));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _save() async {
    final emailErr = Validators.emailError(_email.text, required: false);
    if (emailErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(emailErr)));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).updateProfile(
            name: _name.text.trim(),
            email: _email.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Datos guardados')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudieron guardar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider);
    if (user != null && !_loaded) {
      _name.text = user.name;
      _email.text = user.email ?? '';
      _loaded = true;
    }
    final photoUrl = user?.photoUrl;

    return Scaffold(
      appBar: AppBar(title: const Text('Mis datos')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 52,
                  backgroundColor: AppTheme.primarySoft,
                  backgroundImage: (photoUrl != null && photoUrl.isNotEmpty) ? NetworkImage(photoUrl) : null,
                  child: (photoUrl == null || photoUrl.isEmpty)
                      ? const Icon(Icons.person, size: 52, color: AppTheme.primary)
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: AppTheme.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _uploadingPhoto ? null : _pickPhoto,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: _uploadingPhoto
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.camera_alt, size: 18, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text('Toca la cámara para cambiar tu foto',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(height: 24),
          _Label('Nombre'),
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Tu nombre completo')),
          const SizedBox(height: 16),
          _Label('Correo'),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'tucorreo@ejemplo.com'),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Guardando...' : 'Guardar cambios'),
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
