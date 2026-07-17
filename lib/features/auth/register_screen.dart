import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth_errors.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../data/repositories/repositories.dart';
import '../../providers/repository_providers.dart';
import '../../providers/session_providers.dart';
import 'legal_view.dart';

/// Crear cuenta (Stitch: "crear_cuenta"). Nombre, correo, contraseña y foto de
/// perfil OBLIGATORIA (requisito del onboarding).
///
/// TODO(auth): conectar a Supabase Auth (sign up con correo+contraseña) y subir
/// la foto a Supabase Storage. Hoy crea la sesión del tesorero de ejemplo (mock).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _legalAccepted = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Escribe tu nombre')));
      return;
    }
    final emailErr = Validators.emailError(_email.text);
    if (emailErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(emailErr)));
      return;
    }
    if (_password.text.length < 8) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('La contraseña debe tener al menos 8 caracteres')));
      return;
    }
    if (!_legalAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debes aceptar los términos, la privacidad y el deslinde')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).signUp(
            email: _email.text.trim(),
            password: _password.text,
            name: _name.text.trim().isEmpty ? 'Administrador' : _name.text.trim(),
          );
      // Registra la aceptación legal del usuario recién creado.
      final newUser = ref.read(sessionProvider);
      if (newUser != null) {
        await ref.read(authRepositoryProvider).acceptAllLegal(userId: newUser.id);
      }
    } on EmailConfirmationRequired catch (e) {
      // Cuenta creada pero falta confirmar el correo: no hay sesión todavía.
      if (!mounted) return;
      setState(() => _busy = false);
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Revisa tu correo'),
          content: Text(e.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      if (mounted) context.go(Routes.login);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyAuthMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: AppTheme.primarySoft,
                    child: const Icon(Icons.add_a_photo_outlined, size: 36, color: AppTheme.primary),
                  ),
                  const SizedBox(height: 8),
                  Text('Agrega tu foto (obligatoria)',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const _Label('Tu nombre'),
            TextField(controller: _name, decoration: const InputDecoration(hintText: 'Nombre completo')),
            const SizedBox(height: 16),
            const _Label('Correo'),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'tucorreo@ejemplo.com'),
            ),
            const SizedBox(height: 16),
            const _Label('Contraseña'),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Mínimo 8 caracteres'),
            ),
            const SizedBox(height: 20),
            LegalChecks(onChanged: (v) => setState(() => _legalAccepted = v)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_busy || !_legalAccepted) ? null : _create,
              child: Text(_busy ? 'Creando...' : 'Crear cuenta'),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: () => context.go(Routes.login),
                child: const Text('¿Ya tienes cuenta? Entrar',
                    style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      );
}
