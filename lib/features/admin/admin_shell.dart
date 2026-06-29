import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../../providers/realtime_providers.dart';
import '../../providers/session_providers.dart';
import '../auth/ine_upload_screen.dart';
import 'admin_dashboard_screen.dart';
import 'anomalies_screen.dart';
import 'create_committee_screen.dart';
import 'join_requests_screen.dart';
import 'meetings_screen.dart';
import 'members_screen.dart';
import 'notifications_screen.dart';
import 'reports_screen.dart';
import 'profile_screen.dart';

/// Contenedor del tesorero con navegación principal.
/// Pestañas alineadas al diseño de Stitch: Inicio · Vecinos · Reportes · Perfil.
class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _index = 0;

  static const _tabs = <(String, IconData, IconData, Widget)>[
    ('Inicio', Icons.home_outlined, Icons.home, AdminDashboardScreen()),
    ('Vecinos', Icons.people_outline, Icons.people, MembersScreen()),
    ('Reportes', Icons.bar_chart_outlined, Icons.bar_chart, ReportsScreen()),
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
    // Onboarding: un tesorero sin comité debe crear el primero antes de entrar.
    final committeeId = ref.watch(activeCommitteeIdProvider);
    if (committeeId == null) {
      return const CreateCommitteeScreen(isOnboarding: true);
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset(AppInfo.logoAsset, width: 32, height: 32),
            const SizedBox(width: 8),
            Flexible(
              child: Text(AppInfo.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Reunirse',
            icon: const Icon(Icons.groups_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MeetingsScreen()),
            ),
          ),
          const JoinRequestsBadgeButton(),
          const AnomaliesBadgeButton(),
          _NotificationsButton(),
        ],
      ),
      body: IndexedStack(index: _index, children: [for (final t in _tabs) t.$4]),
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
