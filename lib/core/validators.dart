/// Validaciones de captura compartidas por toda la app.
///
/// Reglas de producto:
///  - Correo: formato válido (algo@algo.dominio).
///  - Teléfono: exactamente 10 dígitos (número nacional mexicano, sin lada de
///    país; la lada se elige aparte con el selector de prefijo).
abstract class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Solo los dígitos de un texto (quita espacios, guiones, paréntesis, +, etc.).
  static String digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  static bool isValidEmail(String s) => _email.hasMatch(s.trim());

  /// Teléfono nacional: exactamente 10 dígitos.
  static bool isValidPhone(String s) => digits(s).length == 10;

  /// Devuelve un mensaje de error si el correo no es válido, o null si lo es.
  /// Si [required] es false, un texto vacío se considera válido (campo opcional).
  static String? emailError(String s, {bool required = true}) {
    final t = s.trim();
    if (t.isEmpty) return required ? 'Escribe un correo' : null;
    if (!isValidEmail(t)) return 'El correo no es válido (ej. nombre@correo.com)';
    return null;
  }

  /// Devuelve un mensaje de error si el teléfono no es válido, o null si lo es.
  static String? phoneError(String s, {bool required = true}) {
    final d = digits(s);
    if (d.isEmpty) return required ? 'Escribe un teléfono' : null;
    if (d.length != 10) return 'El teléfono debe tener 10 dígitos';
    return null;
  }
}
