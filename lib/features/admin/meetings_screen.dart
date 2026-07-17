import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/pdf/pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/meeting.dart';
import '../../models/member.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';

/// Reuniones del inmueble: el staff (auxiliar/administrador) convoca, los
/// residentes reciben la notificación, y al finalizar se registra la asistencia.
/// Con [embedded] se omite el AppBar para vivir dentro de "Avisos y reuniones".
class MeetingsScreen extends ConsumerWidget {
  const MeetingsScreen({super.key, this.embedded = false});
  final bool embedded;

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final reasonCtrl = TextEditingController();
    final placeCtrl = TextEditingController();
    DateTime? when;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Convocar reunión', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Motivo')),
              const SizedBox(height: 12),
              TextField(controller: placeCtrl, decoration: const InputDecoration(labelText: 'Lugar')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: ctx,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                    initialDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (date == null || !ctx.mounted) return;
                  final time = await showTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 18, minute: 0));
                  if (time == null) return;
                  setSheet(() => when = DateTime(date.year, date.month, date.day, time.hour, time.minute));
                },
                icon: const Icon(Icons.event),
                label: Text(when == null ? 'Elegir fecha y hora' : formatDateTime(when)),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Convocar')),
            ],
          ),
        ),
      ),
    );

    if (ok != true) return;
    if (reasonCtrl.text.trim().isEmpty || placeCtrl.text.trim().isEmpty || when == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Completa motivo, lugar y fecha/hora.')),
        );
      }
      return;
    }
    final user = ref.read(sessionProvider)!;
    final committeeId = ref.read(activeCommitteeIdProvider)!;
    try {
      await ref.read(authRepositoryProvider).createMeeting(Meeting(
            id: newId(),
            committeeId: committeeId,
            createdById: user.id,
            reason: reasonCtrl.text.trim(),
            place: placeCtrl.text.trim(),
            scheduledAt: when!,
          ));
      ref.invalidate(committeeMeetingsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reunión convocada. Se notificó a los residentes.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
      }
    }
  }

  Future<void> _report(BuildContext context, WidgetRef ref, Meeting m) async {
    final members = ref.read(membersProvider).valueOrNull ?? const <Member>[];
    final committee = ref.read(activeCommitteeProvider).valueOrNull;
    final ids = await ref.read(authRepositoryProvider).meetingAttendance(m.id);
    final names = members.where((mem) => ids.contains(mem.id)).map((mem) => mem.name).toList();
    final bytes = await PdfService.buildMeetingAttendance(
      committeeName: committee?.name ?? 'Inmueble',
      meeting: m,
      attendeeNames: names,
      totalMembers: members.length,
    );
    await PdfService.share(bytes, filename: 'asistencia-${PdfService.shortRef(m.id)}.pdf');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingsAsync = ref.watch(committeeMeetingsProvider);
    return Scaffold(
      appBar: embedded ? null : AppBar(title: const Text('Reuniones')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.groups),
        label: const Text('Nueva reunión'),
      ),
      body: meetingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('No se pudieron cargar: $e')),
        data: (meetings) => meetings.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Aún no has convocado reuniones.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
                ),
              )
            : Builder(builder: (context) {
                final shown = meetingsForDisplay(meetings);
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(committeeMeetingsProvider),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _MeetingCard(
                      meeting: shown[i],
                      onReport: () => _report(context, ref, shown[i]),
                    ),
                  ),
                );
              }),
      ),
    );
  }
}

class _MeetingCard extends StatelessWidget {
  const _MeetingCard({required this.meeting, required this.onReport});
  final Meeting meeting;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final active = meeting.isActive;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: active ? AppTheme.primarySoft : Colors.grey.shade200,
                  child: Icon(active ? Icons.event : Icons.event_available,
                      color: active ? AppTheme.primary : Colors.grey),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meeting.reason, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(meeting.place, style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                ),
                if (active)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppTheme.primary, borderRadius: BorderRadius.circular(12)),
                    child: const Text('Activa', style: TextStyle(color: Colors.white, fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.schedule, size: 16, color: Colors.grey[600]),
              const SizedBox(width: 4),
              Text(formatDateTime(meeting.scheduledAt), style: TextStyle(color: Colors.grey[700])),
            ]),
            const SizedBox(height: 10),
            if (active)
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => _AttendanceScreen(meeting: meeting)),
                ),
                icon: const Icon(Icons.how_to_reg),
                label: const Text('Finalizar y pasar lista'),
              )
            else
              OutlinedButton.icon(
                onPressed: onReport,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Reporte de asistencia'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pasar lista al finalizar una reunión: marca quién asistió.
class _AttendanceScreen extends ConsumerStatefulWidget {
  const _AttendanceScreen({required this.meeting});
  final Meeting meeting;

  @override
  ConsumerState<_AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<_AttendanceScreen> {
  final Set<String> _present = {};
  bool _saving = false;

  Future<void> _finish() async {
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).finishMeeting(
            meetingId: widget.meeting.id,
            attendedMemberIds: _present.toList(),
          );
      ref.invalidate(committeeMeetingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reunión finalizada. Asistencia guardada.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(membersProvider).valueOrNull ?? const <Member>[];
    return Scaffold(
      appBar: AppBar(title: const Text('¿Quién asistió?')),
      body: members.isEmpty
          ? Center(child: Text('Sin residentes en el padrón.', style: TextStyle(color: Colors.grey[600])))
          : ListView(
              padding: const EdgeInsets.all(8),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Marca a los residentes que asistieron a "${widget.meeting.reason}".',
                      style: TextStyle(color: Colors.grey[700])),
                ),
                for (final m in members)
                  CheckboxListTile(
                    value: _present.contains(m.id),
                    onChanged: (v) => setState(() => v == true ? _present.add(m.id) : _present.remove(m.id)),
                    title: Text(m.name),
                    subtitle: Text('Toma #${m.serviceNumber}'),
                  ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: _saving ? null : _finish,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: Text('Finalizar (${_present.length} asistieron)'),
          ),
        ),
      ),
    );
  }
}
