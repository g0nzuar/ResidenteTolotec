import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_info.dart';
import '../../core/auth_errors.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../providers/session_providers.dart';

/// Inicio de sesión (Stitch: "entrar"). Correo + contraseña, con accesos
/// rápidos por huella o PIN.
///
/// TODO(auth): conectar a Supabase Auth (correo+contraseña). Hoy entra como el
/// tesorero de ejemplo (mock) para poder navegar la app.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    final emailErr = Validators.emailError(_email.text);
    if (emailErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(emailErr)));
      return;
    }
    if (_password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Escribe tu contraseña')));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).signIn(
            email: _email.text.trim(),
            password: _password.text,
          );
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
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Image.asset(AppInfo.logoAsset, width: 72, height: 72),
            const SizedBox(height: 16),
            Text('Bienvenido de nuevo', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text('Entra para administrar tus inmuebles',
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 28),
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
              decoration: const InputDecoration(hintText: '••••••••'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _enter,
              child: Text(_busy ? 'Entrando...' : 'Entrar'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _enter,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Huella'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _enter,
                    icon: const Icon(Icons.pin),
                    label: const Text('PIN'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _busy ? null : () => context.go(Routes.forgotPassword),
                child: const Text('¿Olvidaste tu contraseña?',
                    style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => context.go(Routes.register),
                child: const Text('¿No tienes cuenta? Crear cuenta',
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
