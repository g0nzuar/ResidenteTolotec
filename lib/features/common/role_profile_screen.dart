import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/avatar_picker.dart';
import '../../models/enums.dart';
import '../../providers/session_providers.dart';
import '../auth/security_screen.dart';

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
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => ref.read(sessionProvider.notifier).previewRole(UserRole.admin),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Volver al tesorero (demo)'),
        ),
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
