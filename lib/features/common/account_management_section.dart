import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pdf/pdf_service.dart';
import '../../data/repositories/repositories.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import '../auth/legal_view.dart';
import 'report_bug_screen.dart';

/// Sección de privacidad y control de la cuenta, compartida por el perfil de
/// todos los roles. Cubre los derechos ARCO (LFPDPPP):
///  - **Acceso** al aviso de privacidad y términos en cualquier momento,
///  - **Acceso/portabilidad**: descargar mis datos en PDF,
///  - **Cancelación**: eliminar mi cuenta (anonimiza y cierra la sesión).
class AccountManagementSection extends ConsumerStatefulWidget {
  const AccountManagementSection({super.key});

  @override
  ConsumerState<AccountManagementSection> createState() => _AccountManagementSectionState();
}

class _AccountManagementSectionState extends ConsumerState<AccountManagementSection> {
  bool _busy = false;

  Future<void> _exportData() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await ref.read(authRepositoryProvider).exportMyData();
      final methods = await ref.read(paymentMethodsProvider.future);
      final bytes = await PdfService.buildDataExport(
          data, methodLabels: {for (final m in methods) m.code: m.label});
      await PdfService.share(bytes, filename: 'mis-datos.pdf');
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudieron exportar tus datos. Revisa tu conexión.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
      // Éxito: el router redirige al onboarding al quedar la sesión en null.
    } on AccountOwnsCommitteeException catch (e) {
      if (mounted) setState(() => _busy = false);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Primero tu inmueble'),
          content: Text(e.message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido')),
          ],
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo eliminar la cuenta. Inténtalo de nuevo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Aviso de privacidad y términos'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LegalDocsListScreen()),
                    ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Descargar mis datos'),
            subtitle: const Text('Tu perfil, pagos y recibos en PDF'),
            trailing: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chevron_right),
            onTap: _busy ? null : _exportData,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('Reportar un error'),
            subtitle: const Text('Cuéntanos qué pasó, le llega directo al equipo'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ReportBugScreen()),
                    ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: error),
            title: Text('Eliminar mi cuenta', style: TextStyle(color: error)),
            trailing: Icon(Icons.chevron_right, color: error),
            onTap: _busy ? null : _confirmDelete,
          ),
        ],
      ),
    );
  }
}

/// Diálogo de confirmación de borrado: exige escribir "ELIMINAR" para evitar
/// borrados accidentales (acción irreversible).
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  static const _keyword = 'ELIMINAR';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ok = _controller.text.trim().toUpperCase() == _keyword;
    return AlertDialog(
      title: const Text('Eliminar mi cuenta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Se borrarán tus datos personales (nombre, correo, teléfono, foto) y '
            'no podrás volver a entrar con esta cuenta. Tus pagos ya registrados se '
            'conservan de forma anónima en el inmueble por obligación contable.\n\n'
            'Escribe ELIMINAR para confirmar:',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'ELIMINAR'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error),
          onPressed: ok ? () => Navigator.pop(context, true) : null,
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}

/// Lista los textos legales vigentes (Términos, Privacidad, Deslinde) para
/// leerlos en cualquier momento, no solo al registrarse.
class LegalDocsListScreen extends ConsumerWidget {
  const LegalDocsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docsAsync = ref.watch(legalDocumentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidad y términos')),
      body: docsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('No se pudieron cargar los textos. Revisa tu conexión.',
              textAlign: TextAlign.center),
        )),
        data: (docs) {
          if (docs.isEmpty) {
            return const Center(child: Text('Aún no hay textos publicados.'));
          }
          const order = {'terms': 0, 'privacy': 1, 'contract': 2};
          final sorted = [...docs]..sort((a, b) => (order[a.docType] ?? 9).compareTo(order[b.docType] ?? 9));
          return ListView(
            children: [
              for (final doc in sorted)
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(doc.title.isEmpty ? _fallbackTitle(doc.docType) : doc.title),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => LegalDocViewerScreen(doc: doc)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _fallbackTitle(String docType) => switch (docType) {
        'terms' => 'Términos de servicio',
        'privacy' => 'Política de privacidad',
        'contract' => 'Deslinde de responsabilidad',
        _ => 'Documento',
      };
}
