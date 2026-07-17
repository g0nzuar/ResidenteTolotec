/// Configuración de entorno. Permite alternar entre datos mock (por defecto) y
/// el backend real de Supabase, y cambiar el proyecto (dev/prod) sin tocar
/// código, vía `--dart-define`.
///
/// Ejemplos:
///   flutter run --dart-define=USE_SUPABASE=true
///   flutter build apk --dart-define=USE_SUPABASE=true \
///       --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///       --dart-define=SUPABASE_ANON_KEY=sb_publishable_xxx
abstract class AppConfig {
  /// Si es true, la app usa Supabase (Auth + datos). Si es false, usa mocks.
  /// Por defecto TRUE: el backend propio de Inquilino Tolotec ya está migrado.
  /// Para desarrollo con datos mock: `--dart-define=USE_SUPABASE=false`.
  static const bool useSupabase =
      bool.fromEnvironment('USE_SUPABASE', defaultValue: true);

  /// URL del proyecto Supabase de Inquilino Tolotec (rlrgrorwhekbyvhcbrbw).
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://rlrgrorwhekbyvhcbrbw.supabase.co',
  );

  /// Publishable/anon key (segura para el cliente; el RLS protege los datos).
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_qDDkRb5uztkvZolNWRidow_yBDTWVdw',
  );
}
