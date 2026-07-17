import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../../providers/realtime_providers.dart';
import '../../providers/session_providers.dart';
import '../auth/ine_upload_screen.dart';
import '../common/read_only_banner.dart';
import 'admin_dashboard_screen.dart';
import 'admin_manage_screen.dart';
import 'anomalies_screen.dart';
import 'create_committee_screen.dart';
import 'my_committees_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';

/// Contenedor del administrador con navegación principal.
/// Pestañas: Inicio · Administrar · Perfil (residentes y reportes se alcanzan
/// desde las acciones rápidas del inicio).
class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _index = 0;

  static const _tabs = <(String, IconData, IconData, Widget)>[
    ('Inicio', Icons.home_outlined, Icons.home, AdminDashboardScreen()),
    ('Administrar', Icons.admin_panel_settings_outlined, Icons.admin_panel_settings, AdminManageScreen()),
    ('Perfil', Icons.person_outline, Icons.person, ProfileScreen()),
  ];

  @override
  Widget build(BuildContext context) {
    // Escucha en vivo (Realtime): refresca campana/anomalías/avisos sin reiniciar.
    ref.watch(realtimeWatcherProvider);
    // Verificación de identidad: sin INE aprobada, el staff no puede operar.
    final user = ref.watch(sessionProvider);
    if (user != null && user.isBlockedStaff) {
      return const InactiveStaffScreen();
    }
    // Inmueble activo: debe existir en la lista del administrador. Cubre tres
    // casos: (1) tras auditar como otro rol y volver, el activo quedaba en null;
    // (2) el inmueble activo fue archivado/eliminado; (3) alta nueva sin inmueble.
    // Si el activo no es válido pero el admin tiene otros, auto-selecciona el
    // primero; si no tiene ninguno, va al onboarding.
    final committeeId = ref.watch(activeCommitteeIdProvider);
    final mineAsync = ref.watch(myCommitteesProvider);
    final mine = mineAsync.valueOrNull;
    // Válido si existe en la lista, o si la lista aún no carga (asumimos válido
    // para no parpadear cuando ya había un inmueble activo).
    final activeValid = committeeId != null && (mine == null || mine.any((c) => c.id == committeeId));
    if (!activeValid) {
      if (mine == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (mine.isEmpty) {
        return const CreateCommitteeScreen(isOnboarding: true);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(sessionProvider.notifier).setActiveCommittee(mine.first.id);
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const _InmuebleSwitcherTitle(),
        actions: [
          const AnomaliesBadgeButton(),
          _NotificationsButton(),
        ],
      ),
      body: Column(
        children: [
          if (user != null && user.isSuspended)
            const ReadOnlyBanner(
              message: 'Tu cuenta está suspendida: solo lectura. Contacta a soporte para reactivarla.',
            ),
          Expanded(child: IndexedStack(index: _index, children: [for (final t in _tabs) t.$4])),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final (label, icon, selectedIcon, _) in _tabs)
            NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selectedIcon), label: label),
        ],
      ),
    );
  }
}

/// Título de la barra: muestra el inmueble activo y, al tocarlo, abre "Mis
/// inmuebles" para cambiar de inmueble o crear otro (1 admin : N inmuebles).
class _InmuebleSwitcherTitle extends ConsumerWidget {
  const _InmuebleSwitcherTitle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final committee = ref.watch(activeCommitteeProvider).valueOrNull;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MyCommitteesScreen()),
      ),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AppInfo.logoAsset, width: 32, height: 32),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    committee?.name ?? AppInfo.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Cambiar inmueble',
                          style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant)),
                      Icon(Icons.expand_more, size: 14, color: theme.colorScheme.onSurfaceVariant),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Campana de notificaciones con indicador de no leídas.
class _NotificationsButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(myNotificationsProvider).maybeWhen(
          data: (n) => n.where((e) => !e.isRead).length,
          orElse: () => 0,
        );
    return IconButton(
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      ),
    );
  }
}
