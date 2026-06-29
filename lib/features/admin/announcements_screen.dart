import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/announcement.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Avisos a la comunidad (tesorero y vocal pueden crear). Aparecen en el
/// dashboard del vecino. Stitch: avisos.
class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key, this.canCreate = true});
  final bool canCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avisosAsync = ref.watch(announcementsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Avisos')),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _create(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo aviso'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(announcementsProvider);
          ref.invalidate(myAnnouncementReadIdsProvider);
        },
        child: avisosAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('No se pudieron cargar los avisos: $e')),
          data: (avisos) {
            if (avisos.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 160),
                Center(
                    child: Text('Aún no hay avisos.',
                        style: TextStyle(fontSize: 16, color: Colors.grey[600]))),
              ]);
            }
            // Importantes (fijos) primero, luego por fecha más reciente.
            final sorted = [...avisos]..sort((a, b) {
                if (a.isImportant != b.isImportant) return a.isImportant ? -1 : 1;
                return (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
              });
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: sorted.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _AnnouncementCard(sorted[i], isStaff: canCreate),
            );
          },
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    DateTime? expira;
    bool importante = false;
    final maxDate = DateTime.now().add(const Duration(days: 30));

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Nuevo aviso', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Título')),
              const SizedBox(height: 12),
              TextField(
                controller: contentCtrl,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Mensaje para la comunidad'),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: expira != null,
                title: const Text('Definir vigencia'),
                subtitle: Text(expira == null
                    ? 'El aviso deja de mostrarse en la fecha que elijas (máx. 1 mes).'
                    : 'Vence el ${formatDate(expira)}'),
                onChanged: (v) async {
                  if (v == true) {
                    final picked = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime.now(),
                      lastDate: maxDate,
                      initialDate: DateTime.now().add(const Duration(days: 7)),
                    );
                    if (picked != null) setSheet(() => expira = picked);
                  } else {
                    // No se puede quitar la vigencia si es importante.
                    if (!importante) setSheet(() => expira = null);
                  }
                },
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: importante,
                title: const Text('Marcar como importante'),
                subtitle: const Text('Se fija arriba para los vecinos y no se puede descartar (requiere vigencia).'),
                onChanged: (v) async {
                  final on = v ?? false;
                  if (on && expira == null) {
                    final picked = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime.now(),
                      lastDate: maxDate,
                      initialDate: DateTime.now().add(const Duration(days: 7)),
                    );
                    if (picked == null) return; // sin vigencia no se marca importante
                    setSheet(() {
                      expira = picked;
                      importante = true;
                    });
                  } else {
                    setSheet(() => importante = on);
                  }
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Publicar aviso'),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved != true) return;
    if (titleCtrl.text.trim().isEmpty || contentCtrl.text.trim().isEmpty) return;
    if (importante && expira == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Un aviso importante necesita una vigencia.')),
        );
      }
      return;
    }
    final user = ref.read(sessionProvider)!;
    final committeeId = ref.read(activeCommitteeIdProvider)!;
    await ref.read(announcementRepositoryProvider).create(Announcement(
          id: newId(),
          committeeId: committeeId,
          title: titleCtrl.text.trim(),
          content: contentCtrl.text.trim(),
          createdById: user.id,
          createdAt: DateTime.now(),
          expiresAt: expira,
          isImportant: importante,
        ));
    ref.invalidate(announcementsProvider);
  }
}

class _AnnouncementCard extends ConsumerWidget {
  const _AnnouncementCard(this.a, {this.isStaff = false});
  final Announcement a;

  /// Staff (tesorero/vocal): el aviso es tocable para ver quién lo vio.
  /// Vecino: muestra el botón "Marcar como visto".
  final bool isStaff;

  Future<void> _markSeen(WidgetRef ref) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    await ref.read(announcementRepositoryProvider).markRead(
          announcementId: a.id,
          committeeId: a.committeeId,
          userId: user.id,
        );
    ref.invalidate(myAnnouncementReadIdsProvider);
    // Si además existe una notificación de este aviso, márcala leída (campana).
    final notif = ref.read(myNotificationsProvider).maybeWhen(
          data: (list) {
            for (final n in list) {
              if (!n.isRead && n.data != null && n.data!['announcement_id'] == a.id) return n;
            }
            return null;
          },
          orElse: () => null,
        );
    if (notif != null) {
      await ref.read(notificationRepositoryProvider).markRead(notif.id);
      ref.invalidate(myNotificationsProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Para el vecino: si ya marcó ESTE aviso como visto (tabla announcement_reads,
    // independiente de las notificaciones, por eso ahora sí es confiable).
    final seen = isStaff
        ? false
        : ref.watch(myAnnouncementReadIdsProvider).maybeWhen(
            data: (ids) => ids.contains(a.id),
            orElse: () => false,
          );

    final card = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                backgroundColor: AppTheme.primarySoft,
                child: Icon(Icons.campaign_outlined, color: AppTheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a.isImportant)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.red.shade600,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.push_pin, size: 13, color: Colors.white),
                            SizedBox(width: 4),
                            Text('Importante', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    Text(a.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(a.content),
                    if (a.expiresAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('Vigente hasta el ${formatDate(a.expiresAt)}',
                            style: TextStyle(fontSize: 12.5, color: Colors.orange.shade800, fontWeight: FontWeight.w600)),
                      ),
                    if (a.createdAt != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.schedule, size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 4),
                          Text('Publicado el ${formatDateTime(a.createdAt)}',
                              style: TextStyle(fontSize: 12.5, color: Colors.grey[600])),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (isStaff) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.visibility_outlined, size: 16, color: AppTheme.primary),
                const SizedBox(width: 4),
                Text('Ver quién lo vio',
                    style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
              ],
            ),
          ] else ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: seen
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, size: 18, color: Colors.green.shade600),
                        const SizedBox(width: 4),
                        Text('Visto', style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600)),
                      ],
                    )
                  : OutlinedButton.icon(
                      onPressed: () => _markSeen(ref),
                      icon: const Icon(Icons.done, size: 18),
                      label: const Text('Marcar como visto'),
                    ),
            ),
          ],
        ],
      ),
    );

    if (!isStaff) return Card(child: card);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AnnouncementReadsScreen(announcement: a)),
        ),
        child: card,
      ),
    );
  }
}

/// Quién se dio por enterado de un aviso (vista del tesorero/vocal).
class AnnouncementReadsScreen extends ConsumerWidget {
  const AnnouncementReadsScreen({super.key, required this.announcement});
  final Announcement announcement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readsAsync = ref.watch(announcementReadsProvider(
      (committeeId: announcement.committeeId, announcementId: announcement.id),
    ));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quién lo vio'),
        actions: [
          IconButton(
            tooltip: 'Descargar reporte',
            icon: const Icon(Icons.download_outlined),
            onPressed: () async {
              final reads = readsAsync.valueOrNull;
              if (reads == null) return;
              final committee = ref.read(activeCommitteeProvider).valueOrNull;
              final bytes = await PdfService.buildAnnouncementReads(
                announcementTitle: announcement.title,
                committeeName: committee?.name ?? '',
                reads: reads,
              );
              await PdfService.share(bytes, filename: 'quien-vio-${announcement.title}.pdf');
            },
          ),
        ],
      ),
      body: readsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
        data: (reads) {
          if (reads.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Todavía nadie con cuenta en la app recibió este aviso, '
                  'o aún no hay vecinos registrados como usuarios.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ),
            );
          }
          final leidos = reads.where((r) => r.isRead).length;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Card(
                  color: AppTheme.primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.done_all, color: AppTheme.primary),
                        const SizedBox(width: 12),
                        Text('$leidos de ${reads.length} ya lo vieron',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: reads.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final r = reads[i];
                    return ListTile(
                      leading: Icon(
                        r.isRead ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: r.isRead ? Colors.green.shade600 : Colors.grey,
                      ),
                      title: Text(r.name),
                      subtitle: Text(r.isRead
                          ? (r.readAt != null ? 'Visto el ${formatDateTime(r.readAt)}' : 'Visto')
                          : 'Sin ver'),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
