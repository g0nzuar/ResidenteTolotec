import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/committee_vocab.dart';
import '../../core/mexico.dart';
import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import 'view_models/create_committee_view_model.dart';

/// Crear un comité. Se usa tanto en el onboarding (primer comité obligatorio)
/// como para que el tesorero agregue otro comité (multi-tenant).
///
/// [isOnboarding] cambia el copy y oculta el botón de regresar.
class CreateCommitteeScreen extends ConsumerStatefulWidget {
  const CreateCommitteeScreen({super.key, this.isOnboarding = false});
  final bool isOnboarding;

  @override
  ConsumerState<CreateCommitteeScreen> createState() => _CreateCommitteeScreenState();
}

class _CreateCommitteeScreenState extends ConsumerState<CreateCommitteeScreen> {
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _municipality = TextEditingController();
  final _locality = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _municipality.dispose();
    _locality.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final result = await ref.read(createCommitteeViewModelProvider.notifier).submit(
          name: _name.text.trim(),
          location: _location.text.trim(),
          municipality: _municipality.text.trim(),
          locality: _locality.text.trim(),
        );
    if (!mounted) return;
    switch (result.status) {
      case CreateCommitteeStatus.validationError:
      case CreateCommitteeStatus.failed:
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message ?? 'No se pudo crear el inmueble')));
      case CreateCommitteeStatus.created:
        if (!widget.isOnboarding) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vmState = ref.watch(createCommitteeViewModelProvider);
    final vm = ref.read(createCommitteeViewModelProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isOnboarding,
        title: Text(widget.isOnboarding ? 'Crea tu inmueble' : 'Nuevo inmueble'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (widget.isOnboarding) ...[
            Center(child: Image.asset(AppInfo.logoAsset, width: 72, height: 72)),
            const SizedBox(height: 12),
            Text('Vamos a registrar tu inmueble',
                textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Podrás cambiar estos datos después.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 24),
          ],
          const _Label('Nombre del inmueble'),
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Ej. Departamentos Reforma')),
          const SizedBox(height: 16),
          const _Label('¿Qué tipo de inmueble administras?'),
          SegmentedButton<PropertyKind>(
            segments: const [
              ButtonSegment(
                  value: PropertyKind.rental, label: Text('Renta'), icon: Icon(Icons.key_outlined)),
              ButtonSegment(
                  value: PropertyKind.residential,
                  label: Text('Residencial'),
                  icon: Icon(Icons.apartment_outlined)),
            ],
            selected: {vmState.propertyKind},
            onSelectionChanged: (s) => vm.setPropertyKind(s.first),
          ),
          const SizedBox(height: 4),
          Text(
            vmState.propertyKind == PropertyKind.rental
                ? 'Cobras renta a tus inquilinos.'
                : 'Cobras cuota de mantenimiento a los vecinos del residencial.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          const _Label('Estado'),
          DropdownButtonFormField<String>(
            initialValue: vmState.state,
            isExpanded: true,
            decoration: const InputDecoration(hintText: 'Elige tu estado'),
            items: [for (final s in mexicanStates) DropdownMenuItem(value: s, child: Text(s))],
            onChanged: vm.setState,
          ),
          const SizedBox(height: 16),
          const _Label('Municipio'),
          TextField(controller: _municipality, decoration: const InputDecoration(hintText: 'Ej. Toluca')),
          const SizedBox(height: 16),
          const _Label('Localidad / Colonia'),
          TextField(controller: _locality, decoration: const InputDecoration(hintText: 'Ej. La Esperanza')),
          const SizedBox(height: 16),
          const _Label('Referencia adicional (opcional)'),
          TextField(controller: _location, decoration: const InputDecoration(hintText: 'Calle, manzana, etc.')),
          const SizedBox(height: 8),
          Text(
              'La ${CommitteeVocab.forKind(vmState.propertyKind).feeLower} la fijas después en la ficha de cada residente.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: vmState.submitting ? null : _create,
            icon: vmState.submitting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check),
            label: Text(vmState.submitting ? 'Creando...' : 'Crear inmueble'),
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
