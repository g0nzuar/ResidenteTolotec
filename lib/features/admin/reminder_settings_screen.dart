import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_providers.dart';

/// "Recordar X días antes": con cuántos días de anticipación se avisa el
/// vencimiento de la renta, a ti y a tus residentes. Es GLOBAL del administrador
/// (un valor para todos sus inmuebles). Las rentas diarias avisan el mismo día.
/// Ver CLAUDE.md > Recordatorios de vencimiento.
class ReminderSettingsScreen extends ConsumerStatefulWidget {
  const ReminderSettingsScreen({super.key});

  @override
  ConsumerState<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends ConsumerState<ReminderSettingsScreen> {
  static const int _min = 0;
  static const int _max = 15;

  late int _days;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _days = ref.read(sessionProvider)?.reminderDaysBefore ?? 3;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).setReminderDays(_days);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listo. Así avisaremos los vencimientos.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  String get _summary {
    if (_days == 0) return 'Avisaremos el mismo día del vencimiento.';
    if (_days == 1) return 'Avisaremos 1 día antes del vencimiento.';
    return 'Avisaremos $_days días antes del vencimiento.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final saved = ref.watch(sessionProvider)?.reminderDaysBefore ?? 3;

    return Scaffold(
      appBar: AppBar(title: const Text('Recordatorios de renta')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Cuando se acerca el pago de la renta, te avisamos a ti y al residente '
            '(notificación y campana). Elige con cuántos días de anticipación.',
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.4),
          ),
          const SizedBox(height: 24),
          Card(
            color: AppTheme.primarySoft,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  Text('Recordar con anticipación',
                      style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primary)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        iconSize: 32,
                        onPressed: _days > _min ? () => setState(() => _days--) : null,
                        icon: const Icon(Icons.remove),
                        tooltip: 'Menos días',
                      ),
                      const SizedBox(width: 24),
                      SizedBox(
                        width: 96,
                        child: Column(
                          children: [
                            Text('$_days',
                                style: theme.textTheme.displayMedium?.copyWith(
                                    color: AppTheme.primary, fontWeight: FontWeight.w800)),
                            Text(_days == 1 ? 'día antes' : 'días antes',
                                style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filledTonal(
                        iconSize: 32,
                        onPressed: _days < _max ? () => setState(() => _days++) : null,
                        icon: const Icon(Icons.add),
                        tooltip: 'Más días',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.info_outline, size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_summary,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Las rentas diarias avisan el mismo día, sin importar este ajuste.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: (_saving || _days == saved) ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
