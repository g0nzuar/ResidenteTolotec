import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/share_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/anomaly_report.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Lista de anomalías reportadas por los vecinos (tesorero/vocal). Las
/// pendientes van arriba y marcadas en rojo.
class AnomaliesScreen extends ConsumerWidget {
  const AnomaliesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anomaliesAsync = ref.watch(committeeAnomaliesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Desperfectos reportados')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(committeeAnomaliesProvider),
        child: anomaliesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
          data: (list) => list.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 160),
                  Center(
                    child: Text('Sin desperfectos reportados.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
                  ),
                ])
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _AnomalyTile(list[i]),
                ),
        ),
      ),
    );
  }
}

/// Botón de barra con contador ROJO de anomalías pendientes (tesorero/vocal).
class AnomaliesBadgeButton extends ConsumerWidget {
  const AnomaliesBadgeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingAnomaliesCountProvider);
    return IconButton(
      tooltip: 'Desperfectos reportados',
      icon: Badge(
        isLabelVisible: pending > 0,
        backgroundColor: Colors.red,
        label: Text('$pending'),
        child: const Icon(Icons.build_outlined),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AnomaliesScreen()),
      ),
    );
  }
}

class _AnomalyTile extends StatelessWidget {
  const _AnomalyTile(this.a);
  final AnomalyReport a;

  @override
  Widget build(BuildContext context) {
    final pending = !a.isAttended;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: pending ? Colors.red.shade50 : Colors.green.shade50,
          child: Icon(pending ? Icons.report_problem : Icons.check_circle,
              color: pending ? Colors.red.shade600 : Colors.green.shade600),
        ),
        isThreeLine: a.createdAt != null,
        title: Text(a.failureType, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${a.reporterName} · ${a.address}'),
            if (a.createdAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('Reportada el ${formatDateTime(a.createdAt)}',
                    style: TextStyle(fontSize: 12.5, color: Colors.grey[600])),
              ),
          ],
        ),
        trailing: pending
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.red.shade600, borderRadius: BorderRadius.circular(12)),
                child: const Text('Pendiente', style: TextStyle(color: Colors.white, fontSize: 12)),
              )
            : const Text('Atendida', style: TextStyle(color: Colors.green)),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AnomalyDetailScreen(anomaly: a)),
        ),
      ),
    );
  }
}

/// Detalle de una anomalía: contactar al vecino por WhatsApp y marcar atendida.
class AnomalyDetailScreen extends ConsumerWidget {
  const AnomalyDetailScreen({super.key, required this.anomaly});
  final AnomalyReport anomaly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Desperfecto')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(anomaly.failureType, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  _row(Icons.person_outline, anomaly.reporterName),
                  _row(Icons.place_outlined, anomaly.address),
                  if (anomaly.reporterPhone != null && anomaly.reporterPhone!.isNotEmpty)
                    _row(Icons.phone_outlined, anomaly.reporterPhone!),
                  if (anomaly.details != null && anomaly.details!.isNotEmpty)
                    _row(Icons.notes_outlined, anomaly.details!),
                  if (anomaly.createdAt != null)
                    _row(Icons.schedule, 'Reportada el ${formatDateTime(anomaly.createdAt)}'),
                  if (anomaly.isAttended && anomaly.attendedAt != null)
                    _row(Icons.event_available, 'Atendida el ${formatDateTime(anomaly.attendedAt)}'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(anomaly.isAttended ? Icons.check_circle : Icons.report_problem,
                          size: 18, color: anomaly.isAttended ? Colors.green : Colors.red),
                      const SizedBox(width: 6),
                      Text(anomaly.isAttended ? 'Atendida' : 'Pendiente',
                          style: TextStyle(
                            color: anomaly.isAttended ? Colors.green.shade700 : Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          )),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (anomaly.reporterPhone != null && anomaly.reporterPhone!.isNotEmpty)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.whatsapp),
              onPressed: () async {
                // Excepción a "todo por imagen": aquí va el saludo como texto y
                // el detalle del reporte como imagen adjunta.
                final bytes = await PdfService.buildAnomalyReport(
                  anomaly: anomaly,
                  committeeName: committee?.name ?? '',
                );
                await ShareService.sharePdfAsImage(
                  bytes,
                  filename: 'reporte-${PdfService.shortRef(anomaly.id)}',
                  caption: 'Buen día. Le escribo con respecto a la atención del '
                      'reporte #${PdfService.shortRef(anomaly.id)}.',
                );
              },
              icon: const Icon(Icons.chat),
              label: const Text('Contactar por WhatsApp'),
            ),
          const SizedBox(height: 12),
          if (!anomaly.isAttended)
            OutlinedButton.icon(
              onPressed: () async {
                final user = ref.read(sessionProvider)!;
                await ref.read(anomalyRepositoryProvider)
                    .markAttended(anomalyId: anomaly.id, byUserId: user.id);
                ref.invalidate(committeeAnomaliesProvider);
                if (context.mounted) Navigator.of(context).pop();
              },
              icon: const Icon(Icons.done_all),
              label: const Text('Marcar como atendida'),
            ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Colors.grey),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
