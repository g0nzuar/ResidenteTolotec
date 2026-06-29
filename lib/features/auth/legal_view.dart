import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/legal_document.dart';
import '../../providers/data_providers.dart';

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

/// Los 3 checks de aceptación legal (Términos, Privacidad, Contrato). Avisa por
/// [onChanged] cuando los 3 están marcados. Lee los textos del super usuario.
class LegalChecks extends ConsumerStatefulWidget {
  const LegalChecks({super.key, required this.onChanged});
  final ValueChanged<bool> onChanged;

  @override
  ConsumerState<LegalChecks> createState() => _LegalChecksState();
}

class _LegalChecksState extends ConsumerState<LegalChecks> {
  final Set<String> _accepted = {};

  void _toggle(String docType, bool? v, int total) {
    setState(() {
      if (v == true) {
        _accepted.add(docType);
      } else {
        _accepted.remove(docType);
      }
    });
    widget.onChanged(_accepted.length >= total && total > 0);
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
          // Sin textos configurados: no se puede bloquear el registro por algo
          // que el super aún no define; se considera aceptado.
          WidgetsBinding.instance.addPostFrameCallback((_) => widget.onChanged(true));
          return const SizedBox.shrink();
        }
        return Column(
          children: [
            for (final d in docs)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _accepted.contains(d.docType),
                onChanged: (v) => _toggle(d.docType, v, docs.length),
                title: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('He leído y acepto '),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => LegalDocViewerScreen(doc: d)),
                      ),
                      child: Text(d.shortLabel,
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          )),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
