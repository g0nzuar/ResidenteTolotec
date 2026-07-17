import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/data_providers.dart';
import '../../providers/realtime_providers.dart';
import '../../providers/session_providers.dart';
import '../admin/anomalies_screen.dart';
import '../admin/announcements_meetings_screen.dart';
import '../admin/members_screen.dart';
import '../admin/notifications_screen.dart';
import '../auth/ine_upload_screen.dart';
import '../common/read_only_banner.dart';
import '../common/role_profile_screen.dart';

/// Contenedor del Vocal (colector): registra pagos, ve y crea avisos.
/// NO ve reportes financieros ni gestión.
class VocalShell extends ConsumerStatefulWidget {
  const VocalShell({super.key});

  @override
  ConsumerState<VocalShell> createState() => _VocalShellState();
}

class _VocalShellState extends ConsumerState<VocalShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    ref.watch(realtimeWatcherProvider); // escucha en vivo (Realtime)
    // Verificación de identidad: sin INE aprobada, el vocal no puede operar.
    final user = ref.watch(sessionProvider);
    if (user != null && user.isBlockedStaff) {
      return const InactiveStaffScreen();
    }
    final frozen = ref.watch(activeCommitteeProvider).valueOrNull?.frozen ?? false;
    final bodies = <Widget>[
      const _VocalHome(),
      Scaffold(appBar: AppBar(title: const Text('Registrar pago')), body: const MembersScreen()),
      const AnnouncementsMeetingsScreen(),
      Scaffold(appBar: AppBar(title: const Text('Mi perfil')), body: const RoleProfileScreen()),
    ];

    return Scaffold(
      body: Column(
        children: [
          if (frozen)
            const ReadOnlyBanner(
              message: 'Este inmueble está en solo lectura porque su administrador está inhabilitado.',
            ),
          Expanded(child: IndexedStack(index: _index, children: bodies)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.add_card_outlined), selectedIcon: Icon(Icons.add_card), label: 'Cobrar'),
          NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note), label: 'Avisos'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}

class _VocalHome extends ConsumerWidget {
  const _VocalHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final paymentsToday = ref.watch(committeePaymentsProvider).valueOrNull?.length ?? 0;
    final avisos = ref.watch(announcementsProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inicio'),
        // Homologado con el Administrador: solo desperfectos (ícono build) y
        // campana; las reuniones viven en la pestaña "Avisos" (segmentos).
        actions: [
          const AnomaliesBadgeButton(),
          IconButton(
            tooltip: 'Notificaciones',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(committeePaymentsProvider);
          ref.invalidate(announcementsProvider);
          ref.invalidate(committeeAnomaliesProvider);
          ref.invalidate(myNotificationsProvider);
        },
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.payments_outlined, size: 32),
              title: const Text('Pagos registrados'),
              trailing: Text('$paymentsToday',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 16),
          Text('Avisos del inmueble', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (avisos.isEmpty)
            Text('Sin avisos.', style: TextStyle(color: theme.colorScheme.onSurfaceVariant))
          else
            for (final a in avisos)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.campaign_outlined),
                  title: Text(a.title),
                  subtitle: Text(a.content, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
        ],
      ),
      ),
    );
  }
}
