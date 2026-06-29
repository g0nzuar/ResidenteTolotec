import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../providers/repository_providers.dart';

/// Recuperar contraseña con un código de 6 dígitos que llega por correo.
/// Paso 1: escribe tu correo → te enviamos el código.
/// Paso 2: escribe el código + tu nueva contraseña.
///
/// Pensado para la app móvil (sin enlaces ni navegador): todo ocurre aquí.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _sendCode() async {
    final err = Validators.emailError(_email.text, required: true);
    if (err != null) {
      _snack(err);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetCode(email: _email.text.trim());
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _busy = false;
      });
      _snack('Te enviamos un código a tu correo. Revisa tu bandeja.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('No se pudo enviar el código: $e');
    }
  }

  Future<void> _resetPassword() async {
    if (_code.text.trim().length != 6) {
      _snack('Escribe el código de 6 dígitos que te llegó por correo');
      return;
    }
    if (_password.text.length < 6) {
      _snack('La nueva contraseña debe tener al menos 6 caracteres');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).resetPasswordWithCode(
            email: _email.text.trim(),
            code: _code.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      _snack('¡Listo! Tu contraseña se actualizó. Ya puedes entrar.');
      context.go(Routes.login);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('No se pudo cambiar la contraseña. Revisa el código: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar contraseña')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              _codeSent ? 'Escribe el código' : '¿Olvidaste tu contraseña?',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              _codeSent
                  ? 'Te enviamos un código de 6 dígitos a ${_email.text.trim()}. '
                      'Escríbelo aquí y elige tu nueva contraseña.'
                  : 'Escribe tu correo y te enviaremos un código para crear una nueva contraseña.',
              style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 28),

            const _Label('Correo'),
            TextField(
              controller: _email,
              enabled: !_codeSent && !_busy,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(hintText: 'tucorreo@ejemplo.com'),
            ),

            if (_codeSent) ...[
              const SizedBox(height: 16),
              const _Label('Código de 6 dígitos'),
              TextField(
                controller: _code,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(hintText: '••••••'),
              ),
              const SizedBox(height: 16),
              const _Label('Nueva contraseña'),
              TextField(
                controller: _password,
                enabled: !_busy,
                obscureText: true,
                decoration: const InputDecoration(hintText: 'Mínimo 6 caracteres'),
              ),
            ],

            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : (_codeSent ? _resetPassword : _sendCode),
              child: Text(_busy
                  ? 'Espera...'
                  : (_codeSent ? 'Cambiar contraseña' : 'Enviar código')),
            ),

            if (_codeSent) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : _sendCode,
                child: const Text('Reenviar código'),
              ),
            ],

            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: _busy ? null : () => context.go(Routes.login),
                child: const Text('Volver a entrar',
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
