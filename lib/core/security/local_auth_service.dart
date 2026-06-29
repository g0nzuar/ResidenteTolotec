import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../ids.dart';

/// Desbloqueo rápido local: PIN de 4 dígitos (hasheado con salt) + huella.
///
/// Es una capa SOBRE la sesión de Supabase (no la reemplaza): protege el acceso
/// en el dispositivo. El PIN nunca se guarda en claro; el hash y el salt viven
/// en el almacenamiento seguro del sistema (Keystore en Android).
class LocalAuthService {
  LocalAuthService({FlutterSecureStorage? storage, LocalAuthentication? localAuth})
      : _storage = storage ?? const FlutterSecureStorage(),
        _auth = localAuth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _auth;

  static const _kHash = 'unlock_pin_hash';
  static const _kSalt = 'unlock_pin_salt';
  static const _kBiometric = 'unlock_biometric_enabled';

  String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  /// ¿Ya hay un PIN configurado (el desbloqueo está activo)?
  Future<bool> isPinSet() async => (await _storage.read(key: _kHash)) != null;

  /// Define/reemplaza el PIN (4 dígitos).
  Future<void> setPin(String pin) async {
    final salt = newId();
    await _storage.write(key: _kSalt, value: salt);
    await _storage.write(key: _kHash, value: _hash(pin, salt));
  }

  /// Verifica el PIN ingresado contra el hash guardado.
  Future<bool> verifyPin(String pin) async {
    final salt = await _storage.read(key: _kSalt);
    final hash = await _storage.read(key: _kHash);
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  Future<bool> isBiometricEnabled() async => (await _storage.read(key: _kBiometric)) == '1';

  Future<void> setBiometricEnabled(bool enabled) =>
      _storage.write(key: _kBiometric, value: enabled ? '1' : '0');

  /// ¿El dispositivo tiene huella/biometría disponible y configurada?
  Future<bool> canUseBiometrics() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  /// Pide la huella; true si la autenticación fue exitosa.
  Future<bool> authenticateBiometric() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Confirma tu identidad para entrar',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: true),
      );
    } catch (_) {
      return false;
    }
  }

  /// Borra el PIN y la preferencia de huella (al cerrar sesión).
  Future<void> clear() async {
    await _storage.delete(key: _kHash);
    await _storage.delete(key: _kSalt);
    await _storage.delete(key: _kBiometric);
  }
}
