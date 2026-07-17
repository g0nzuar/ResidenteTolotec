import 'package:flutter/material.dart';

import 'admins_screen.dart';
import 'global_committees_screen.dart';
import 'global_residents_screen.dart';

/// Panel "Global" del Superadmin: administradores, inmuebles y residentes de
/// TODO el sistema, en 3 segmentos embebidos (mismo patrón que Avisos y
/// reuniones del administrador). Ver CLAUDE.md > Superadmin.
class GlobalScreen extends StatefulWidget {
  const GlobalScreen({super.key});

  @override
  State<GlobalScreen> createState() => _GlobalScreenState();
}

enum _GlobalSegment { admins, committees, residents }

class _GlobalScreenState extends State<GlobalScreen> {
  _GlobalSegment _segment = _GlobalSegment.admins;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Global')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<_GlobalSegment>(
                segments: const [
                  ButtonSegment(
                      value: _GlobalSegment.admins,
                      label: Text('Administradores'),
                      icon: Icon(Icons.manage_accounts_outlined)),
                  ButtonSegment(
                      value: _GlobalSegment.committees,
                      label: Text('Inmuebles'),
                      icon: Icon(Icons.groups_outlined)),
                  ButtonSegment(
                      value: _GlobalSegment.residents,
                      label: Text('Residentes'),
                      icon: Icon(Icons.people_outline)),
                ],
                selected: {_segment},
                onSelectionChanged: (s) => setState(() => _segment = s.first),
              ),
            ),
          ),
          Expanded(
            child: switch (_segment) {
              _GlobalSegment.admins => const AdminsScreen(embedded: true),
              _GlobalSegment.committees => const GlobalCommitteesScreen(embedded: true),
              _GlobalSegment.residents => const GlobalResidentsScreen(embedded: true),
            },
          ),
        ],
      ),
    );
  }
}
