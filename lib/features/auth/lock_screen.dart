import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/lock_providers.dart';

/// Pantalla de desbloqueo rápido: huella (si está activa) o PIN de 4 dígitos.
/// Aparece encima de la sesión ya iniciada (no vuelve a pedir correo/contraseña).
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _entered = '';
  bool _error = false;
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeBiometric());
  }

  Future<void> _maybeBiometric() async {
    final svc = ref.read(localAuthServiceProvider);
    final canUse = await svc.canUseBiometrics() && await svc.isBiometricEnabled();
    if (!mounted) return;
    setState(() => _biometricAvailable = canUse);
    if (canUse) {
      final ok = await svc.authenticateBiometric();
      if (ok && mounted) ref.read(lockProvider.notifier).unlock();
    }
  }

  Future<void> _onDigit(String d) async {
    if (_entered.length >= 4) return;
    setState(() {
      _error = false;
      _entered += d;
    });
    if (_entered.length == 4) {
      final ok = await ref.read(localAuthServiceProvider).verifyPin(_entered);
      if (ok) {
        ref.read(lockProvider.notifier).unlock();
      } else {
        if (!mounted) return;
        setState(() {
          _error = true;
          _entered = '';
        });
      }
    }
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const Spacer(),
              Image.asset(AppInfo.logoAsset, width: 64, height: 64),
              const SizedBox(height: 16),
              Text('Escribe tu PIN', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                _error ? 'PIN incorrecto, intenta de nuevo' : 'Para entrar a ${AppInfo.name}',
                style: TextStyle(color: _error ? AppTheme.danger : theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _entered.length ? AppTheme.primary : Colors.transparent,
                        border: Border.all(color: AppTheme.primary, width: 2),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              _NumPad(
                onDigit: _onDigit,
                onBackspace: _backspace,
                onBiometric: _biometricAvailable ? _maybeBiometric : null,
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _NumPad extends StatelessWidget {
  const _NumPad({required this.onDigit, required this.onBackspace, this.onBiometric});
  final void Function(String) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;

  @override
  Widget build(BuildContext context) {
    Widget key(Widget child, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.all(8),
          child: SizedBox(
            width: 76,
            height: 76,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                shape: const CircleBorder(),
                padding: EdgeInsets.zero,
                minimumSize: const Size(76, 76),
              ),
              onPressed: onTap,
              child: child,
            ),
          ),
        );

    Widget digit(String d) =>
        key(Text(d, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)), () => onDigit(d));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [digit('1'), digit('2'), digit('3')]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [digit('4'), digit('5'), digit('6')]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [digit('7'), digit('8'), digit('9')]),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            onBiometric != null
                ? key(const Icon(Icons.fingerprint, size: 30), onBiometric)
                : const SizedBox(width: 92),
            digit('0'),
            key(const Icon(Icons.backspace_outlined, size: 26), onBackspace),
          ],
        ),
      ],
    );
  }
}
