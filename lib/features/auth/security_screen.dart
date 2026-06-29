import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/lock_providers.dart';

/// Configuración del desbloqueo rápido: PIN de 4 dígitos y huella.
class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  bool _loading = true;
  bool _pinSet = false;
  bool _canBiometric = false;
  bool _biometricOn = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final svc = ref.read(localAuthServiceProvider);
    final pinSet = await svc.isPinSet();
    final canBio = await svc.canUseBiometrics();
    final bioOn = await svc.isBiometricEnabled();
    if (!mounted) return;
    setState(() {
      _pinSet = pinSet;
      _canBiometric = canBio;
      _biometricOn = bioOn;
      _loading = false;
    });
  }

  Future<void> _setupPin() async {
    final pin = await _askPin('Crea un PIN de 4 dígitos');
    if (pin == null) return;
    final confirm = await _askPin('Confírmalo');
    if (confirm == null) return;
    if (pin != confirm) {
      _snack('Los PIN no coinciden, intenta de nuevo');
      return;
    }
    await ref.read(localAuthServiceProvider).setPin(pin);
    await _load();
    _snack('Desbloqueo rápido activado');
  }

  Future<void> _removeLock() async {
    await ref.read(localAuthServiceProvider).clear();
    await _load();
    _snack('Desbloqueo rápido desactivado');
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      // Pide la huella una vez para confirmar que funciona antes de activar.
      final ok = await ref.read(localAuthServiceProvider).authenticateBiometric();
      if (!ok) {
        _snack('No se pudo verificar la huella');
        return;
      }
    }
    await ref.read(localAuthServiceProvider).setBiometricEnabled(value);
    await _load();
  }

  Future<String?> _askPin(String title) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(hintText: '4 dígitos', counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.length == 4) Navigator.pop(ctx, ctrl.text);
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Seguridad')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Protege la app en este teléfono con un PIN o tu huella. '
                  'No reemplaza tu cuenta, solo agiliza la entrada.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.pin_outlined),
                        title: Text(_pinSet ? 'Cambiar PIN' : 'Activar desbloqueo con PIN'),
                        subtitle: Text(_pinSet ? 'El desbloqueo está activo' : 'Crea un PIN de 4 dígitos'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _setupPin,
                      ),
                      if (_pinSet && _canBiometric) ...[
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(Icons.fingerprint),
                          title: const Text('Entrar con huella'),
                          value: _biometricOn,
                          onChanged: _toggleBiometric,
                        ),
                      ],
                      if (_pinSet) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.lock_open_outlined, color: Colors.red),
                          title: const Text('Quitar desbloqueo'),
                          onTap: _removeLock,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
