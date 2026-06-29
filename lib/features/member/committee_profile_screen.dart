import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/whatsapp.dart';
import '../../core/widgets/verification.dart';
import '../../models/committee.dart';
import '../../models/staff_profile.dart';
import '../../providers/data_providers.dart';
import '../../providers/session_providers.dart';

/// Vista del vecino: el perfil de su comité y de los miembros del staff
/// (tesorero/vocal), con los badges de verificación y datos de contacto.
class CommitteeProfileScreen extends ConsumerWidget {
  const CommitteeProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    final staffAsync = ref.watch(committeeStaffProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Mi comité')),
      body: committee == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _CommitteeCard(committee: committee),
                if (!committee.isVerified) const UnverifiedBanner(text: kUnverifiedCommitteeText),
                const SizedBox(height: 16),
                Text('Responsables del comité', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                staffAsync.when(
                  loading: () => const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
                  error: (e, _) => Text('No se pudieron cargar: $e'),
                  data: (staff) => staff.isEmpty
                      ? Text('Sin responsables registrados con cuenta.',
                          style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
                      : Column(
                          children: [
                            for (final s in staff)
                              _StaffCard(staff: s, committeeVerified: committee.isVerified),
                          ],
                        ),
                ),
              ],
            ),
    );
  }
}

class _CommitteeCard extends StatelessWidget {
  const _CommitteeCard({required this.committee});
  final Committee committee;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppTheme.primarySoft,
                  child: Icon(Icons.water_drop_outlined, color: AppTheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(committee.name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (committee.location != null && committee.location!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  Icon(Icons.place_outlined, size: 18, color: Colors.grey[600]),
                  const SizedBox(width: 6),
                  Expanded(child: Text(committee.location!)),
                ]),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: committee.isVerified
                  ? const VerifiedChip(label: 'Comité verificado')
                  : const PendingChip(label: 'Comité sin verificar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaffCard extends StatelessWidget {
  const _StaffCard({required this.staff, required this.committeeVerified});
  final StaffProfile staff;
  final bool committeeVerified;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = staff.photoUrl != null && staff.photoUrl!.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppTheme.primarySoft,
                  backgroundImage: hasPhoto ? NetworkImage(staff.photoUrl!) : null,
                  child: hasPhoto
                      ? null
                      : Text(staff.name.isNotEmpty ? staff.name[0].toUpperCase() : '?',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(staff.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(staff.role.label, style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (staff.ineApproved)
                  const VerifiedChip(label: 'INE verificada')
                else
                  const PendingChip(label: 'INE sin verificar'),
                if (staff.phone != null && staff.phone!.isNotEmpty)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      foregroundColor: AppTheme.whatsapp,
                    ),
                    onPressed: () => WhatsApp.send(
                      phone: staff.phone,
                      message: 'Hola ${staff.name}, le escribo de mi comité de agua.',
                    ),
                    icon: const Icon(Icons.chat, size: 18),
                    label: Text(staff.phone!),
                  ),
              ],
            ),
            if (!committeeVerified) ...[
              const SizedBox(height: 4),
              const UnverifiedBanner(text: kUnverifiedMemberText),
            ],
          ],
        ),
      ),
    );
  }
}
