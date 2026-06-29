import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/ids.dart';
import '../../core/mexico.dart';
import '../../core/theme/app_theme.dart';
import '../../models/committee.dart';
import '../../models/enums.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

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
  final _tariff = TextEditingController(text: '150');
  String? _state;
  BillingFrequency _frequency = BillingFrequency.monthly;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _municipality.dispose();
    _locality.dispose();
    _tariff.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    final tariff = double.tryParse(_tariff.text.trim());
    if (name.isEmpty || tariff == null || tariff <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe el nombre y una cuota válida')),
      );
      return;
    }
    setState(() => _saving = true);
    final user = ref.read(sessionProvider)!;
    final committee = Committee(
      id: newId(),
      name: name,
      adminId: user.id,
      tariffAmount: tariff,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      state: _state,
      municipality: _municipality.text.trim().isEmpty ? null : _municipality.text.trim(),
      locality: _locality.text.trim().isEmpty ? null : _locality.text.trim(),
      billingFrequency: _frequency,
      createdAt: DateTime.now(),
    );
    try {
      await ref.read(committeeRepositoryProvider).create(committee);
      await ref.read(sessionProvider.notifier).setActiveCommittee(committee.id);
      ref.invalidate(myCommitteesProvider);
      ref.invalidate(activeCommitteeProvider);
      if (!mounted) return;
      if (!widget.isOnboarding) Navigator.of(context).pop();
    } catch (e) {
      // Nunca dejar el botón "Creando..." colgado: liberar y mostrar el error.
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear el comité: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isOnboarding,
        title: Text(widget.isOnboarding ? 'Crea tu comité' : 'Nuevo comité'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (widget.isOnboarding) ...[
            Center(child: Image.asset(AppInfo.logoAsset, width: 72, height: 72)),
            const SizedBox(height: 12),
            Text('Vamos a registrar tu comité de agua',
                textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Podrás cambiar estos datos después.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 24),
          ],
          const _Label('Nombre del comité'),
          TextField(controller: _name, decoration: const InputDecoration(hintText: 'Ej. Comité La Esperanza')),
          const SizedBox(height: 16),
          const _Label('Estado'),
          DropdownButtonFormField<String>(
            initialValue: _state,
            isExpanded: true,
            decoration: const InputDecoration(hintText: 'Elige tu estado'),
            items: [for (final s in mexicanStates) DropdownMenuItem(value: s, child: Text(s))],
            onChanged: (v) => setState(() => _state = v),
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
          const SizedBox(height: 16),
          const _Label('Cuota por periodo'),
          TextField(
            controller: _tariff,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: '\$ '),
          ),
          const SizedBox(height: 16),
          const _Label('Periodicidad de cobro'),
          DropdownButtonFormField<BillingFrequency>(
            initialValue: _frequency,
            items: [
              for (final f in BillingFrequency.values)
                DropdownMenuItem(value: f, child: Text(f.label)),
            ],
            onChanged: (v) => setState(() => _frequency = v ?? _frequency),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: _saving ? null : _create,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check),
            label: Text(_saving ? 'Creando...' : 'Crear comité'),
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
