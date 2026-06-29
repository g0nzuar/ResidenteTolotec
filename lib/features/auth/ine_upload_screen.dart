import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_info.dart';
import '../../core/image_util.dart';
import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../providers/session_providers.dart';

/// El tesorero/vocal sube su INE (ambos lados) para verificación. Mientras no
/// esté aprobada por el super usuario, no puede operar. Una vez aprobada, queda
/// bloqueada (no se puede cambiar ni borrar).
class IneUploadScreen extends ConsumerStatefulWidget {
  const IneUploadScreen({super.key});

  @override
  ConsumerState<IneUploadScreen> createState() => _IneUploadScreenState();
}

class _IneUploadScreenState extends ConsumerState<IneUploadScreen> {
  Uint8List? _front;
  Uint8List? _back;
  bool _saving = false;

  Future<void> _pick(bool front) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final bytes = ImageUtil.compressDocument(await picked.readAsBytes());
    setState(() {
      if (front) {
        _front = bytes;
      } else {
        _back = bytes;
      }
    });
  }

  Future<void> _submit() async {
    if (_front == null || _back == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).submitIne(
            front: _front!,
            frontExt: 'jpg',
            back: _back!,
            backExt: 'jpg',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('INE enviada. El super usuario la revisará.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo enviar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider);
    final status = user?.ineStatus ?? IdentityStatus.none;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Verificar mi INE')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _StatusCard(status: status, reason: user?.ineRejectReason),
          const SizedBox(height: 16),
          if (status == IdentityStatus.approved)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Tu identidad ya está verificada. Por seguridad, la INE no se '
                  'puede cambiar ni borrar.',
                ),
              ),
            )
          else ...[
            Text('Sube tu credencial de elector (INE) por ambos lados. Solo el '
                'super usuario de El Agua podrá verla, para verificar tu identidad.',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            _SidePicker(label: 'Frente de la INE', bytes: _front, onTap: () => _pick(true)),
            const SizedBox(height: 12),
            _SidePicker(label: 'Reverso de la INE', bytes: _back, onTap: () => _pick(false)),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: (_front != null && _back != null && !_saving) ? _submit : null,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.upload_outlined),
              label: Text(status == IdentityStatus.pending ? 'Reemplazar y reenviar' : 'Enviar a revisión'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pantalla que ve un tesorero/vocal cuya INE aún NO está aprobada: no puede
/// hacer ninguna actividad hasta verificarse. Reemplaza todo el shell.
class InactiveStaffScreen extends ConsumerWidget {
  const InactiveStaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);
    final status = user?.ineStatus ?? IdentityStatus.none;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(AppInfo.logoAsset, width: 28, height: 28),
            const SizedBox(width: 8),
            const Text(AppInfo.name, style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
            child: const Text('Salir'),
          ),
        ],
      ),
      body: Center(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              switch (status) {
                IdentityStatus.pending => Icons.hourglass_top,
                IdentityStatus.rejected => Icons.error_outline,
                _ => Icons.badge_outlined,
              },
              size: 64,
              color: status == IdentityStatus.rejected ? Colors.red.shade600 : AppTheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              switch (status) {
                IdentityStatus.pending => 'Tu INE está en revisión',
                IdentityStatus.rejected => 'Tu INE fue rechazada',
                _ => 'Verifica tu identidad',
              },
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              switch (status) {
                IdentityStatus.pending =>
                  'En cuanto el super usuario apruebe tu INE podrás usar la app. '
                      'Si ya te avisaron, toca "Ya tengo respuesta".',
                IdentityStatus.rejected => 'Corrige lo indicado y vuelve a subir tu INE.',
                _ => 'Para poder realizar cualquier actividad deberás subir tu INE.',
              },
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: Colors.grey[700], height: 1.4),
            ),
            if (status == IdentityStatus.rejected && (user?.ineRejectReason?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Motivo: ${user!.ineRejectReason!}',
                          style: TextStyle(color: Colors.red.shade900, height: 1.3)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const IneUploadScreen()),
              ),
              icon: const Icon(Icons.upload_outlined),
              label: Text(status == IdentityStatus.none ? 'Subir mi INE' : 'Ver/actualizar mi INE'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                await ref.read(sessionProvider.notifier).refreshUser();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Estado actualizado')),
                  );
                }
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Ya tengo respuesta'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status, this.reason});
  final IdentityStatus status;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final (color, icon, text) = switch (status) {
      IdentityStatus.none => (Colors.orange, Icons.badge_outlined, 'Aún no has subido tu INE.'),
      IdentityStatus.pending => (Colors.blue, Icons.hourglass_top, 'Tu INE está en revisión.'),
      IdentityStatus.approved => (Colors.green, Icons.verified, 'INE verificada.'),
      IdentityStatus.rejected => (
          Colors.red,
          Icons.error_outline,
          'Tu INE fue rechazada${reason != null && reason!.isNotEmpty ? ': $reason' : ''}. Vuelve a subirla.'
        ),
    };
    return Card(
      color: color.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}

class _SidePicker extends StatelessWidget {
  const _SidePicker({required this.label, required this.bytes, required this.onTap});
  final String label;
  final Uint8List? bytes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 160,
        decoration: BoxDecoration(
          color: AppTheme.primarySoft.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: bytes != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(bytes!, fit: BoxFit.cover),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(Icons.edit, color: Colors.white, size: 18),
                        onPressed: onTap,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_a_photo_outlined, size: 32, color: AppTheme.primary),
                  const SizedBox(height: 8),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.primary)),
                ],
              ),
      ),
    );
  }
}
