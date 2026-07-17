import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/phone_field.dart';
import '../../models/anomaly_report.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// El vecino reporta una anomalía (fuga, sin agua, etc.). El reporte le llega
/// como NOTIFICACIÓN al tesorero y al vocal, que luego lo contactan por WhatsApp.
class ReportAnomalyScreen extends ConsumerStatefulWidget {
  const ReportAnomalyScreen({super.key, required this.member});
  final Member member;

  @override
  ConsumerState<ReportAnomalyScreen> createState() => _ReportAnomalyScreenState();
}

class _ReportAnomalyScreenState extends ConsumerState<ReportAnomalyScreen> {
  /// null = aún no elige (usa el primero del catálogo como default visual).
  String? _falla;
  late final _direccion = TextEditingController(text: widget.member.address ?? '');
  // El teléfono del padrón viene en internacional; mostramos solo los últimos
  // 10 dígitos (número nacional) en el campo.
  late final _celular = TextEditingController(text: _localFrom(widget.member.phone));
  String _dial = kDefaultDialCode;
  final _detalles = TextEditingController();
  bool _sending = false;

  static String _localFrom(String? phone) {
    final d = Validators.digits(phone ?? '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  @override
  void dispose() {
    _direccion.dispose();
    _celular.dispose();
    _detalles.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_direccion.text.trim().isEmpty) {
      _snack('Escribe la dirección de la falla');
      return;
    }
    final phoneErr = Validators.phoneError(_celular.text);
    if (phoneErr != null) {
      _snack(phoneErr);
      return;
    }
    setState(() => _sending = true);
    final user = ref.read(sessionProvider);
    final options = ref.read(failureTypesProvider).valueOrNull?.where((f) => f.isActive).toList() ?? const [];
    final falla = _falla ?? (options.isNotEmpty ? options.first.name : 'Otro');
    try {
      await ref.read(anomalyRepositoryProvider).report(AnomalyReport(
            id: newId(),
            committeeId: widget.member.committeeId,
            memberId: widget.member.id,
            reporterName: widget.member.name,
            reporterPhone: composeInternationalPhone(_dial, _celular.text),
            failureType: falla,
            address: _direccion.text.trim(),
            details: _detalles.text.trim().isEmpty ? null : _detalles.text.trim(),
            createdById: user?.id,
            createdAt: DateTime.now(),
          ));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reporte enviado. Tu administrador ya fue notificado.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _snack('No se pudo enviar el reporte: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(failureTypesProvider).valueOrNull?.where((f) => f.isActive).toList() ?? const [];
    final fallaNames = options.isEmpty ? const ['Otro'] : [for (final f in options) f.name];
    final currentFalla = fallaNames.contains(_falla) ? _falla! : fallaNames.first;

    return Scaffold(
      appBar: AppBar(title: const Text('Reportar desperfecto')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Cuéntale a tu administrador qué está pasando. Le llegará un aviso al administrador y al auxiliar, y te contactarán.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          const Text('Tipo de falla', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            // Key por la lista: al pasar del fallback ('Otro') al catálogo real
            // (async), fuerza a recrear el estado interno para que respete el
            // nuevo `initialValue` (si no, quedaría fijo en el primer valor).
            key: ValueKey(fallaNames.join(',')),
            initialValue: currentFalla,
            items: [for (final f in fallaNames) DropdownMenuItem(value: f, child: Text(f))],
            onChanged: (v) => setState(() => _falla = v ?? _falla),
          ),
          const SizedBox(height: 16),
          const Text('Dirección de la falla', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(controller: _direccion, decoration: const InputDecoration(hintText: 'Dónde está la falla')),
          const SizedBox(height: 16),
          const Text('Tu celular con WhatsApp', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          PhoneField(
            controller: _celular,
            dialCode: _dial,
            onDialCodeChanged: (d) => setState(() => _dial = d),
            hintText: 'Para que tu administrador te contacte',
          ),
          const SizedBox(height: 16),
          const Text('Detalles (opcional)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _detalles,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'Desde cuándo, qué tan grave, etc.'),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: _sending ? null : _enviar,
            icon: _sending
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send),
            label: Text(_sending ? 'Enviando...' : 'Enviar reporte'),
          ),
        ],
      ),
    );
  }
}
