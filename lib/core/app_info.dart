/// Identidad de marca de la app, centralizada para ajustarla en un solo lugar.
///
/// No hardcodees el nombre en pantallas ni mensajes: usa [AppInfo.name].
abstract class AppInfo {
  /// Nombre visible de la app.
  static const String name = 'Residente TOLOTEC';

  /// Eslogan para bienvenida/splash.
  static const String tagline = 'Las rentas de tus inmuebles, al día';

  /// Dominio de marketing que aparece al pie de los recibos.
  static const String domain = 'inquilino.tolotec.com';

  /// Leyenda de marketing al pie de cada recibo (el recibo es viral).
  static String get receiptFooter => 'Recibo generado con $name — $domain';

  /// Ruta del logo (ajolote con casita, fondo transparente) en assets.
  static const String logoAsset = 'assets/branding/inquilino_tolotec.png';
}
