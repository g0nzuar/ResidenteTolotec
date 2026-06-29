import 'package:url_launcher/url_launcher.dart';

import 'app_info.dart';

/// Utilidades para compartir por WhatsApp vía links `wa.me`.
///
/// WhatsApp es el canal central del producto (no email). El mensaje siempre
/// lleva la leyenda de la marca al pie: cada recibo compartido es marketing.
abstract class WhatsApp {
  static String get _brandFooter => 'Recibo generado con ${AppInfo.name} — ${AppInfo.domain}';

  /// Normaliza un teléfono mexicano a formato internacional para wa.me.
  /// Asume México (52) si no trae lada de país. Devuelve solo dígitos.
  static String normalizePhoneMx(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('52')) return digits;
    return '52$digits';
  }

  /// Construye la URL wa.me con mensaje prearmado. Si no hay teléfono, abre
  /// WhatsApp para que el tesorero elija el contacto manualmente.
  static Uri link({String? phone, required String message}) {
    final text = Uri.encodeComponent(message);
    final hasPhone = phone != null && phone.trim().isNotEmpty;
    final number = hasPhone ? normalizePhoneMx(phone) : '';
    return Uri.parse('https://wa.me/$number?text=$text');
  }

  /// Mensaje estándar de recibo de pago.
  static String receiptMessage({
    required String memberName,
    required String committeeName,
    required double amount,
    required String period,
  }) {
    return 'Hola $memberName, recibimos tu pago de \$${amount.toStringAsFixed(0)} '
        'del periodo $period en $committeeName.\n\n$_brandFooter';
  }

  /// Abre WhatsApp con el mensaje. Devuelve false si no se pudo abrir.
  static Future<bool> send({String? phone, required String message}) async {
    final uri = link(phone: phone, message: message);
    if (!await canLaunchUrl(uri)) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
