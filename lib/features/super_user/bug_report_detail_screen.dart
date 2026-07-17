import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../models/bug_report.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Detalle de un reporte de bug: quién lo mandó, descripción, captura (si
/// hay) y "Marcar atendida". Sin acuse de vuelta al usuario que reportó.
class BugReportDetailScreen extends ConsumerWidget {
  const BugReportDetailScreen({super.key, required this.report});
  final BugReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final users = ref.watch(allUsersProvider).valueOrNull ?? const [];
    final reporter = users.where((u) => u.id == report.reporterId).firstOrNull;
    final reporterRole = reporter == null
        ? null
        : (reporter.isSuperUser ? 'Superadmin' : reporter.roleDefault.label);
    final committees = ref.watch(allCommitteesProvider).valueOrNull ?? const [];
    final committee = report.committeeId == null
        ? null
        : committees.where((c) => c.id == report.committeeId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Reporte de error')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(report.description, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  _row(Icons.person_outline,
                      reporterRole == null ? (reporter?.name ?? 'Usuario') : '${reporter?.name ?? 'Usuario'} · $reporterRole'),
                  if (reporter?.email != null && reporter!.email!.isNotEmpty)
                    _row(Icons.email_outlined, reporter.email!),
                  if (committee != null) _row(Icons.apartment_outlined, committee.name),
                  if (report.createdAt != null)
                    _row(Icons.schedule, 'Reportado el ${formatDateTime(report.createdAt)}'),
                  if (report.isAttended && report.attendedAt != null)
                    _row(Icons.event_available, 'Atendido el ${formatDateTime(report.attendedAt)}'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(report.isAttended ? Icons.check_circle : Icons.report_problem,
                          size: 18, color: report.isAttended ? Colors.green : Colors.red),
                      const SizedBox(width: 6),
                      Text(report.isAttended ? 'Atendido' : 'Pendiente',
                          style: TextStyle(
                            color: report.isAttended ? Colors.green.shade700 : Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          )),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (report.screenshotPath != null) ...[
            const SizedBox(height: 16),
            _Screenshot(path: report.screenshotPath!),
          ],
          const SizedBox(height: 20),
          if (!report.isAttended)
            OutlinedButton.icon(
              onPressed: () async {
                final user = ref.read(sessionProvider)!;
                await ref.read(bugReportRepositoryProvider)
                    .markAttended(bugReportId: report.id, byUserId: user.id);
                ref.invalidate(allBugReportsProvider);
                if (context.mounted) Navigator.of(context).pop();
              },
              icon: const Icon(Icons.done_all),
              label: const Text('Marcar como atendido'),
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

class _Screenshot extends ConsumerWidget {
  const _Screenshot({required this.path});
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<String>(
      future: ref.read(bugReportRepositoryProvider).screenshotSignedUrl(path),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(
              height: 160, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
        }
        return GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(snap.data!))),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(snap.data!, height: 220, width: double.infinity, fit: BoxFit.cover),
          ),
        );
      },
    );
  }
}

/// Chip mínimo de una tarjeta de lista (usado por el segmento Bugs de Estado).
class BugReportTile extends StatelessWidget {
  const BugReportTile({super.key, required this.report, required this.reporterName, this.reporterRole});
  final BugReport report;
  final String reporterName;

  /// "Administrador" | "Auxiliar" | "Residente" | "Superadmin", si se conoce.
  final String? reporterRole;

  @override
  Widget build(BuildContext context) {
    final pending = !report.isAttended;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: pending ? Colors.red.shade50 : Colors.green.shade50,
          child: Icon(pending ? Icons.bug_report : Icons.check_circle,
              color: pending ? Colors.red.shade600 : Colors.green.shade600),
        ),
        title: Text(report.description, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(reporterRole == null ? reporterName : '$reporterName · $reporterRole'),
        trailing: pending
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.red.shade600, borderRadius: BorderRadius.circular(12)),
                child: const Text('Pendiente', style: TextStyle(color: Colors.white, fontSize: 12)),
              )
            : const Text('Atendido', style: TextStyle(color: Colors.green)),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BugReportDetailScreen(report: report)),
        ),
      ),
    );
  }
}
