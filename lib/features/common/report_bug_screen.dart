import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/ids.dart';
import '../../core/image_util.dart';
import '../../core/theme/app_theme.dart';
import '../../models/bug_report.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Reportar un error de la app: cualquier rol (admin, auxiliar, residente,
/// superadmin) manda una descripción + captura opcional al Superadmin. Sin
/// acuse de vuelta: el usuario solo ve la confirmación de envío.
class ReportBugScreen extends ConsumerStatefulWidget {
  const ReportBugScreen({super.key});

  @override
  ConsumerState<ReportBugScreen> createState() => _ReportBugScreenState();
}

class _ReportBugScreenState extends ConsumerState<ReportBugScreen> {
  final _description = TextEditingController();
  XFile? _screenshot;
  bool _sending = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _screenshot = picked);
  }

  Future<void> _send() async {
    final description = _description.text.trim();
    if (description.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Describe qué pasó.')));
      return;
    }
    final user = ref.read(sessionProvider);
    if (user == null) return;
    setState(() => _sending = true);
    try {
      final bytes = _screenshot == null ? null : ImageUtil.compressDocument(await _screenshot!.readAsBytes());
      await ref.read(bugReportRepositoryProvider).report(
            BugReport(
              id: newId(),
              reporterId: user.id,
              committeeId: ref.read(activeCommitteeIdProvider),
              description: description,
              createdAt: DateTime.now(),
            ),
            screenshot: bytes,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reporte enviado. Gracias por avisar.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo enviar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reportar un error')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Cuéntanos qué pasó: qué intentabas hacer y qué viste en la pantalla. '
            'Tu reporte le llega directo al equipo, sin que tengas que hacer nada más.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          const Text('¿Qué pasó?', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _description,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Ej. Al registrar un pago la app se cerró sola...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Captura de pantalla (opcional)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (_screenshot == null)
            OutlinedButton.icon(
              onPressed: _pickScreenshot,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Adjuntar captura'),
            )
          else
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.image_outlined, color: AppTheme.primary),
              title: Text(_screenshot!.name, overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Quitar',
                onPressed: () => setState(() => _screenshot = null),
              ),
            ),
          const SizedBox(height: 28),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: _sending ? null : _send,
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
