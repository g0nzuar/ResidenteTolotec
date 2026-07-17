import 'package:flutter/material.dart';

import 'announcements_screen.dart';
import 'meetings_screen.dart';

/// Avisos y reuniones en una sola sección, con dos filtros arriba (mismo patrón
/// que "Deben | Al corriente"). Cada filtro trae su botón de crear: "Nuevo
/// aviso" o "Nueva reunión".
class AnnouncementsMeetingsScreen extends StatefulWidget {
  const AnnouncementsMeetingsScreen({super.key});

  @override
  State<AnnouncementsMeetingsScreen> createState() => _AnnouncementsMeetingsScreenState();
}

class _AnnouncementsMeetingsScreenState extends State<AnnouncementsMeetingsScreen> {
  bool _showMeetings = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Avisos y reuniones')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Avisos'), icon: Icon(Icons.campaign_outlined)),
                ButtonSegment(value: true, label: Text('Reuniones'), icon: Icon(Icons.groups_outlined)),
              ],
              selected: {_showMeetings},
              onSelectionChanged: (s) => setState(() => _showMeetings = s.first),
            ),
          ),
          // Cada sección conserva su propio botón flotante de crear.
          Expanded(
            child: _showMeetings
                ? const MeetingsScreen(embedded: true)
                : const AnnouncementsScreen(embedded: true),
          ),
        ],
      ),
    );
  }
}
