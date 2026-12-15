import 'package:material_ui/material_ui.dart';

/// Paleta y tema de la app (claymorfismo).
///
/// El claymorfismo imita objetos de plastilina: superficies pastel muy
/// redondeadas que parecen "infladas", con una sombra exterior suave y
/// difusa, un brillo interior arriba-izquierda y un sombreado interior
/// abajo-derecha.
class ClayColors {
  ClayColors._();

  static const background = Color(0xFFEEF0FB);
  static const ink = Color(0xFF2E2A47); // texto principal
  static const inkSoft = Color(0xFF6E6A8A); // texto secundario

  static const primary = Color(0xFF7B6CF6); // lila
  static const primaryDeep = Color(0xFF5B4BDB);

  // Superficies pastel por módulo
  static const lilac = Color(0xFFE3DDFF);
  static const peach = Color(0xFFFFE0D1);
  static const mint = Color(0xFFD3F4E6);
  static const sky = Color(0xFFD6E9FF);
  static const butter = Color(0xFFFFF0C7);
  static const rose = Color(0xFFFFD8E1);
  static const surface = Color(0xFFF8F8FF);

  // Acentos (iconos y números)
  static const orange = Color(0xFFFF8A5C);
  static const green = Color(0xFF2FBF8A);
  static const blue = Color(0xFF4A8CFF);
  static const red = Color(0xFFFF5C7A);
  static const amber = Color(0xFFF5B83D);
}

class ClayTheme {
  ClayTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: ClayColors.primary,
      primary: ClayColors.primary,
      surface: ClayColors.background,
    );
    const radius = BorderRadius.all(Radius.circular(28));

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: ClayColors.background,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: ClayColors.ink,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: ClayColors.ink,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: ClayColors.ink,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: ClayColors.ink),
        bodyMedium: TextStyle(fontSize: 14, color: ClayColors.inkSoft),
        labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ClayColors.ink,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: ClayColors.surface,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ClayColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: ClayColors.primary,
        thumbColor: ClayColors.primary,
        trackHeight: 6,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ClayColors.primary,
        linearTrackColor: ClayColors.lilac,
      ),
    );
  }
}
