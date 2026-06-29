import 'package:flutter/material.dart';

/// Tema visual de la app, derivado de los sistemas de diseño de Stitch
/// (carpeta `Stitch/`): "AguaAdmin" (claro) y "Luminous Depth" (oscuro).
///
/// Principios (DESIGN.md + brief): accesibilidad 55+ (tipografía y toques
/// grandes), teal de agua como primario, verde WhatsApp para compartir, formas
/// redondeadas, sin neón ni gradientes.
///
/// Tipografía: "Plus Jakarta Sans" empaquetada en `assets/fonts/` (subset
/// latino estático con pesos 400/500/600/700). Se aplica vía `fontFamily` y
/// también la usa el PDF del recibo.
class AppTheme {
  AppTheme._();

  // Marca
  static const Color primary = Color(0xFF0F766E); // teal agua
  static const Color primarySoft = Color(0xFFE6F4F1); // teal muy claro (chips/cards)
  static const Color whatsapp = Color(0xFF22C55E); // verde "Compartir por WhatsApp"
  static const Color danger = Color(0xFFBA1A1A);

  // Claro
  static const Color _lightBg = Color(0xFFF7F9FB);
  static const Color _lightOnSurface = Color(0xFF191C1E);

  // Oscuro (Luminous Depth)
  static const Color _darkPrimary = Color(0xFF49D7F4);
  static const Color _darkBg = Color(0xFF121414);
  static const Color _darkSurface = Color(0xFF1E2020);
  static const Color _darkOnSurface = Color(0xFFE2E2E2);

  /// Escala tipográfica grande (accesibilidad). Compartida por ambos temas.
  static const TextTheme _textTheme = TextTheme(
    displaySmall: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
    titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 18),
    bodyMedium: TextStyle(fontSize: 17),
    labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  );

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      surface: _lightBg,
      onSurface: _lightOnSurface,
      error: danger,
    );
    return _base(scheme, _lightBg);
  }

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: _darkPrimary,
      brightness: Brightness.dark,
      primary: _darkPrimary,
      onPrimary: const Color(0xFF00363F),
      surface: _darkSurface,
      onSurface: _darkOnSurface,
    );
    return _base(scheme, _darkBg);
  }

  static ThemeData _base(ColorScheme scheme, Color scaffoldBg) {
    final onAppBar = scheme.brightness == Brightness.dark ? _darkOnSurface : primary;
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: 'PlusJakartaSans',
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: _textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: onAppBar,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: onAppBar),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surfaceContainerLowest,
        indicatorColor: scheme.primary,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? scheme.onPrimary : scheme.onSurfaceVariant);
        }),
      ),
    );
  }
}
