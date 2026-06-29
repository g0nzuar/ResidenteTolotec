import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/enums.dart';
import '../../providers/session_providers.dart';
import '../auth/security_screen.dart';
import 'committee_settings_screen.dart';
import 'create_committee_screen.dart';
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
                leading: const Icon(Icons.lock_outline),
                title: const Text('Seguridad (PIN / huella)'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const SecurityScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        // DEMO: previsualizar la app con otros roles (solo versión mock).
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 20),
                    const SizedBox(width: 8),
                    Text('Ver la app como… (demo)', style: theme.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Es solo una vista previa con TU misma cuenta, por eso verás tu nombre y foto '
                  'en todos los roles. Para probar de verdad (foto, nombre y acuses por separado), '
                  'entra con la cuenta de cada vecino.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('Vocal'),
                      onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.vocal),
                    ),
                    ActionChip(
                      label: const Text('Vecino'),
                      onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.member),
                    ),
                    ActionChip(
                      label: const Text('Super usuario'),
                      onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.admin, superUser: true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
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
