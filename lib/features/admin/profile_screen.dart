import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/session_providers.dart';
import '../auth/security_screen.dart';
import 'committee_settings_screen.dart';
import 'create_committee_screen.dart';
import 'join_requests_screen.dart';
import 'meetings_screen.dart';
import 'tariff_screen.dart';

/// Mi perfil (tesorero): datos + foto (obligatoria) y cerrar sesión.
/// Aún sin edición real; placeholder funcional para la primera versión.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 8),
        Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: AppTheme.primarySoft,
                backgroundImage: (user?.photoUrl != null && user!.photoUrl!.isNotEmpty)
                    ? NetworkImage(user.photoUrl!)
                    : null,
                child: (user?.photoUrl == null || user!.photoUrl!.isEmpty)
                    ? Text(
                        (user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                        style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: AppTheme.primary),
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              Text(user?.name ?? 'Tesorero', style: theme.textTheme.headlineSmall),
              Text(user?.roleDefault.label ?? '',
                  style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Mis datos'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const EditProfileScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.attach_money),
                title: const Text('Cuota y periodicidad'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const TariffScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Datos del comité'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const CommitteeSettingsScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.add_business_outlined),
                title: const Text('Crear otro comité'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const CreateCommitteeScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.person_add_alt),
                title: const Text('Solicitudes para unirse'),
                subtitle: const Text('Aprobar vecinos que quieren seguir tu comité'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const JoinRequestsScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.groups),
                title: const Text('Reunirse'),
                subtitle: const Text('Convocar reunión y pasar lista'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const MeetingsScreen()),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Seguridad (PIN / huella)'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const SecurityScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        // Solo si un super usuario está previsualizando este rol: volver.
        if (ref.watch(previewingProvider)) ...[
          FilledButton.icon(
            onPressed: () => ref.read(sessionProvider.notifier).exitPreview(),
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Volver a Super usuario'),
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          onPressed: () => ref.read(sessionProvider.notifier).logout(),
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }
}
