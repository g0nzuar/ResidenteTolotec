/// Identidad de marca de la app, centralizada para ajustarla en un solo lugar.
///
/// No hardcodees el nombre en pantallas ni mensajes: usa [AppInfo.name].
abstract class AppInfo {
  /// Nombre visible de la app.
  static const String name = 'El Agua';

  /// Eslogan para bienvenida/splash.
  static const String tagline = 'Gestión sencilla para comités de agua';

  /// Dominio de marketing que aparece al pie de los recibos.
  static const String domain = 'elagua.tolotec.com';

  /// Leyenda de marketing al pie de cada recibo (el recibo es viral).
  static String get receiptFooter => 'Recibo generado con $name — $domain';

  /// Ruta del logo (ajolote) en assets.
  static const String logoAsset = 'assets/branding/ajolotec.png';
}
