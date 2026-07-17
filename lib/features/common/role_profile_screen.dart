import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/avatar_picker.dart';
import '../../models/enums.dart';
import '../../providers/session_providers.dart';
import '../admin/join_requests_screen.dart';
import '../admin/meetings_screen.dart';
import '../auth/security_screen.dart';
import 'account_management_section.dart';

/// Perfil simple para vocal/vecino/super: datos + cerrar sesión, y (en demo)
/// volver a la vista de tesorero.
class RoleProfileScreen extends ConsumerWidget {
  const RoleProfileScreen({super.key});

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
              const AvatarPicker(radius: 48),
              const SizedBox(height: 8),
              Text('Toca la cámara para cambiar tu foto',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              Text(user?.name ?? '', style: theme.textTheme.headlineSmall),
              Text(
                user?.isSuperUser == true ? 'Super usuario' : (user?.roleDefault.label ?? ''),
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Seguridad (PIN / huella)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SecurityScreen()),
            ),
          ),
        ),
        if (user?.roleDefault == UserRole.vocal && user?.isSuperUser != true) ...[
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_add_alt),
              title: const Text('Solicitudes para unirse'),
              subtitle: const Text('Aprobar residentes que quieren unirse al inmueble'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const JoinRequestsScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.groups),
              title: const Text('Reunirse'),
              subtitle: const Text('Convocar reunión y pasar lista'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MeetingsScreen()),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (ref.watch(previewingProvider))
          FilledButton.icon(
            onPressed: () => ref.read(sessionProvider.notifier).exitPreview(),
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Volver a Super usuario'),
          )
        else if (user?.isSuperUser == true)
          Card(
            color: theme.colorScheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.visibility_outlined, size: 20),
                      const SizedBox(width: 8),
                      Text('Ver la app como… (auditoría)', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Previsualiza la app con tu misma cuenta para auditar cada rol.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: Text(UserRole.admin.label),
                        onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.admin),
                      ),
                      ActionChip(
                        label: Text(UserRole.vocal.label),
                        onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.vocal),
                      ),
                      ActionChip(
                        label: Text(UserRole.member.label),
                        onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.member),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        const AccountManagementSection(),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => ref.read(sessionProvider.notifier).logout(),
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
