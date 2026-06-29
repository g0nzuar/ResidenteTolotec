import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_theme.dart';
import '../../models/legal_document.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Pantalla para leer un texto legal completo.
class LegalDocViewerScreen extends StatelessWidget {
  const LegalDocViewerScreen({super.key, required this.doc});
  final LegalDocument doc;

  @override
  Widget build(BuildContext context) {
    final empty = doc.content.trim().isEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(doc.title.isEmpty ? 'Documento' : doc.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(
          empty
              ? 'El responsable de la app aún no ha publicado este texto.'
              : doc.content,
          style: TextStyle(height: 1.5, color: empty ? Colors.grey : null),
        ),
      ),
    );
  }
}

/// Gate: si el usuario en sesión aún no ha aceptado los textos legales, lo
/// obliga a aceptarlos antes de entrar a la app (cubre a invitados que no
/// pasaron por el registro). Envuelve cada shell por rol en el router.
class LegalGate extends ConsumerWidget {
  const LegalGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accepted = ref.watch(legalAcceptedProvider);
    return accepted.when(
      data: (ok) => ok ? child : const LegalAcceptanceScreen(),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      // Ante un error de red no bloqueamos el acceso a la app.
      error: (_, _) => child,
    );
  }
}

/// Pantalla de aceptación legal de primer login (cualquier rol).
class LegalAcceptanceScreen extends ConsumerStatefulWidget {
  const LegalAcceptanceScreen({super.key});

  @override
  ConsumerState<LegalAcceptanceScreen> createState() => _LegalAcceptanceScreenState();
}

class _LegalAcceptanceScreenState extends ConsumerState<LegalAcceptanceScreen> {
  bool _accepted = false;
  bool _saving = false;

  Future<void> _continue() async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).acceptAllLegal(userId: user.id);
      ref.invalidate(legalAcceptedProvider);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar. Cierra sesión y vuelve a entrar e inténtalo otra vez.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Antes de continuar', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Para usar ${AppInfo.name} necesitas leer y aceptar lo siguiente:',
              style: theme.textTheme.bodyLarge?.copyWith(color: Colors.grey[700])),
          const SizedBox(height: 16),
          LegalChecks(onChanged: (v) => setState(() => _accepted = v)),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: (_accepted && !_saving) ? _continue : null,
            child: Text(_saving ? 'Guardando...' : 'Aceptar y continuar'),
          ),
        ],
      ),
    );
  }
}

/// Los 2 checks de aceptación legal. Avisa por [onChanged] cuando ambos están
/// marcados. Lee los textos del super usuario.
class LegalChecks extends ConsumerStatefulWidget {
  const LegalChecks({super.key, required this.onChanged});
  final ValueChanged<bool> onChanged;

  @override
  ConsumerState<LegalChecks> createState() => _LegalChecksState();
}

class _LegalChecksState extends ConsumerState<LegalChecks> {
  // Dos checks: (1) Términos + Privacidad (con dos enlaces), (2) Deslinde.
  bool _tosPriv = false;
  bool _contract = false;

  void _emit() => widget.onChanged(_tosPriv && _contract);

  LegalDocument? _find(List<LegalDocument> docs, String type) {
    for (final d in docs) {
      if (d.docType == type) return d;
    }
    return null;
  }

  Widget _link(LegalDocument? doc, String fallback) {
    final label = (doc != null && doc.title.isNotEmpty) ? doc.title : fallback;
    return GestureDetector(
      onTap: doc == null
          ? null
          : () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => LegalDocViewerScreen(doc: doc)),
              ),
      child: Text(label,
          style: const TextStyle(
            color: AppTheme.primary,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
          )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(legalDocumentsProvider);
    return docsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(8),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('No se pudieron cargar los textos legales: $e',
          style: const TextStyle(color: Colors.red)),
      data: (docs) {
        if (docs.isEmpty) {
          // Sin textos configurados: no se bloquea por algo que el super no define.
          WidgetsBinding.instance.addPostFrameCallback((_) => widget.onChanged(true));
          return const SizedBox.shrink();
        }
        final terms = _find(docs, 'terms');
        final privacy = _find(docs, 'privacy');
        final contract = _find(docs, 'contract');
        return Column(
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _tosPriv,
              onChanged: (v) {
                setState(() => _tosPriv = v ?? false);
                _emit();
              },
              title: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('He leído y acepto los '),
                  _link(terms, 'Términos de servicio'),
                  const Text(' y la '),
                  _link(privacy, 'Política de privacidad'),
                ],
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _contract,
              onChanged: (v) {
                setState(() => _contract = v ?? false);
                _emit();
              },
              title: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('He leído y acepto el '),
                  _link(contract, 'Deslinde de responsabilidad'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
