import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../common/account_management_section.dart';
import 'catalogs_screen.dart';
import 'super_user_shell.dart';

/// "Administrar" del Superadmin: catálogos globales, cuentas y textos
/// legales. Concentra tareas de configuración que antes vivían repartidas en
/// Global y Perfil.
class ManageScreen extends StatelessWidget {
  const ManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Administrar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.list_alt_outlined, color: AppTheme.primary),
              title: const Text('Administrar catálogos'),
              subtitle: const Text('Formas de pago, categorías de gasto y tipos de desperfecto'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CatalogsScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.manage_accounts_outlined, color: AppTheme.primary),
              title: const Text('Cuentas'),
              subtitle: const Text('Todas las cuentas de la app: rol, datos, revisión de INE'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const UsersAdminScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.gavel_outlined, color: AppTheme.primary),
              title: const Text('Textos legales'),
              subtitle: const Text('Términos, Privacidad y Deslinde (los acepta cada usuario al registrarse)'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LegalDocsEditorScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.attribution_outlined, color: AppTheme.primary),
              title: const Text('Aviso de privacidad y términos'),
              subtitle: const Text('Vista de lectura, la misma que ve cualquier usuario'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LegalDocsListScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
