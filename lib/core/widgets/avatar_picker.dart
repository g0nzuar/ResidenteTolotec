import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../image_util.dart';
import '../theme/app_theme.dart';
import '../../providers/session_providers.dart';

/// Foto de perfil con botón de cámara para cambiarla. La usa cualquier rol
/// (tesorero, vocal, vecino, super). Antes de subir, reduce la imagen a 512x512
/// JPEG ~85% ([ImageUtil.compressAvatar]) para no gastar espacio.
class AvatarPicker extends ConsumerStatefulWidget {
  const AvatarPicker({super.key, this.radius = 48});
  final double radius;

  @override
  ConsumerState<AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends ConsumerState<AvatarPicker> {
  bool _uploading = false;

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final raw = await picked.readAsBytes();
      final bytes = ImageUtil.compressAvatar(raw);
      await ref.read(sessionProvider.notifier).uploadAvatar(bytes: bytes, fileExt: 'jpg');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto actualizada')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo subir la foto: $e')));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider);
    final photoUrl = user?.photoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;
    return Stack(
      children: [
        CircleAvatar(
          radius: widget.radius,
          backgroundColor: AppTheme.primarySoft,
          backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
          child: hasPhoto
              ? null
              : Text(
                  (user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                  style: TextStyle(
                      fontSize: widget.radius * 0.7, fontWeight: FontWeight.w700, color: AppTheme.primary),
                ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Material(
            color: AppTheme.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _uploading ? null : _pickPhoto,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _uploading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.camera_alt, size: 18, color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
