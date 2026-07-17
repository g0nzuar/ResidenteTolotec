import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/format.dart';
import '../../core/image_util.dart';
import '../../models/contract.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Contrato firmado del residente: el administrador sube 1+ IMÁGENES a un bucket
/// privado y el residente puede consultarlas. NO es firma electrónica. Patrón
/// análogo a INE (compresión + URLs firmadas). Ver CLAUDE.md > Contrato firmado.
class MemberContractScreen extends ConsumerStatefulWidget {
  const MemberContractScreen({super.key, required this.member, this.readOnly = false});
  final Member member;

  /// Solo lectura: el residente consulta SU contrato (sin subir ni borrar).
  final bool readOnly;

  @override
  ConsumerState<MemberContractScreen> createState() => _MemberContractScreenState();
}

class _MemberContractScreenState extends ConsumerState<MemberContractScreen> {
  bool _uploading = false;

  Future<void> _addImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = ImageUtil.compressDocument(await picked.readAsBytes());
      final user = ref.read(sessionProvider)!;
      await ref.read(contractRepositoryProvider).upload(
            committeeId: widget.member.committeeId,
            memberId: widget.member.id,
            uploadedById: user.id,
            bytes: bytes,
            fileExt: 'jpg',
          );
      ref.invalidate(memberContractsProvider(widget.member.id));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Imagen del contrato subida.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo subir: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _delete(Contract contract) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitar imagen'),
        content: const Text('Se eliminará esta imagen del contrato. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(contractRepositoryProvider).delete(contract);
      ref.invalidate(memberContractsProvider(widget.member.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imagen eliminada.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contractsAsync = ref.watch(memberContractsProvider(widget.member.id));

    final readOnly = widget.readOnly;
    return Scaffold(
      appBar: AppBar(title: Text(readOnly ? 'Mi contrato' : 'Contrato de ${widget.member.name}')),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: _uploading ? null : _addImage,
              icon: _uploading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add_a_photo_outlined),
              label: const Text('Agregar imagen'),
            ),
      body: contractsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Text('No se pudo cargar el contrato: $e')),
        ),
        data: (contracts) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
              readOnly
                  ? 'Aquí puedes ver las fotos de tu contrato firmado. Solo tú y tu administrador pueden verlas.'
                  : 'Sube fotos del contrato firmado (una por página). Solo tú y ${widget.member.name} '
                      'pueden verlas. No es una firma electrónica.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (contracts.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.description_outlined, size: 48, color: theme.colorScheme.primary),
                      const SizedBox(height: 12),
                      Text(
                        readOnly
                            ? 'Tu administrador aún no ha subido tu contrato.'
                            : 'Aún no hay imágenes del contrato.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final c in contracts)
                _ContractCard(contract: c, onDelete: readOnly ? null : () => _delete(c)),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta con una imagen del contrato: carga la URL firmada, permite verla en
/// grande (tocándola) y quitarla.
class _ContractCard extends ConsumerWidget {
  const _ContractCard({required this.contract, this.onDelete});
  final Contract contract;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urlAsync = ref.watch(contractSignedUrlProvider(contract.storagePath));
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 3 / 2,
            child: urlAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const _BrokenImage(),
              data: (url) => InkWell(
                onTap: () => _openFullScreen(context, url),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const _BrokenImage(),
                ),
              ),
            ),
          ),
          ListTile(
            dense: true,
            title: Text('Subido ${formatDate(contract.createdAt)}'),
            trailing: onDelete == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Quitar imagen',
                    onPressed: onDelete,
                  ),
          ),
        ],
      ),
    );
  }

  void _openFullScreen(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(url, errorBuilder: (_, _, _) => const _BrokenImage()),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrokenImage extends StatelessWidget {
  const _BrokenImage();
  @override
  Widget build(BuildContext context) => Container(
        color: Colors.grey.shade200,
        alignment: Alignment.center,
        child: Icon(Icons.broken_image_outlined, color: Colors.grey.shade500, size: 40),
      );
}
