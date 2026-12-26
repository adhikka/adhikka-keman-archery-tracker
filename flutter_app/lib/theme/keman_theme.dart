import 'package:material_ui/material_ui.dart';

/// Palet dark mode obsidian hangat & kuningan Ottoman (selaras dengan versi web).
abstract final class KemanColors {
  static const Color canvas = Color(0xFF11110F);
  static const Color surface = Color(0xFF191815);
  static const Color elevated = Color(0xFF22211C);
  static const Color input = Color(0xFF141310);
  static const Color bannerBg = Color(0x18D4A259);

  static const Color borderSubtle = Color(0x17ECE8DF);
  static const Color borderStrong = Color(0x2AECE8DF);
  static const Color borderAccent = Color(0x61D4A259);

  static const Color textPrimary = Color(0xFFECE8DF);
  static const Color textSecondary = Color(0xFFA8A296);
  static const Color textMuted = Color(0xFF7E786D);

  static const Color accent = Color(0xFFD4A259);
  static const Color accentHover = Color(0xFFE2B46D);
  static const Color accentInk = Color(0xFF17130C);
  static const Color accentSoft = Color(0x24D4A259);
  static const Color accentTextLight = Color(0xFFF0D7AC);

  static const Color danger = Color(0xFFDF7D72);
  static const Color dangerBg = Color(0x24CF6B5F);
  static const Color dangerSolid = Color(0xFFB64E42);

  static const Color success = Color(0xFF7AB490);
  static const Color successBg = Color(0x2473A987);
}

ThemeData buildKemanTheme() {
  const colorScheme = ColorScheme.dark(
    primary: KemanColors.accent,
    onPrimary: KemanColors.accentInk,
    secondary: KemanColors.accentHover,
    onSecondary: KemanColors.accentInk,
    surface: KemanColors.surface,
    onSurface: KemanColors.textPrimary,
    error: KemanColors.danger,
    onError: Color(0xFF1B0A08),
    outline: KemanColors.borderStrong,
    outlineVariant: KemanColors.borderSubtle,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: KemanColors.canvas,
    canvasColor: KemanColors.canvas,
    dividerColor: KemanColors.borderSubtle,
    fontFamilyFallback: const <String>['sans-serif'],
    textTheme: const TextTheme(
      titleLarge: TextStyle(
        color: KemanColors.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        color: KemanColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
      ),
      bodyMedium: TextStyle(
        color: KemanColors.textPrimary,
        fontSize: 14,
        height: 1.45,
      ),
      bodySmall: TextStyle(
        color: KemanColors.textSecondary,
        fontSize: 12.5,
        height: 1.4,
      ),
      labelMedium: TextStyle(
        color: KemanColors.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KemanColors.input,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      hintStyle: const TextStyle(color: KemanColors.textMuted, fontSize: 13.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: KemanColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: KemanColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: KemanColors.accent, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF25241E),
      contentTextStyle: const TextStyle(color: KemanColors.textPrimary, fontSize: 13.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: KemanColors.borderStrong),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: KemanColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: KemanColors.borderStrong),
      ),
    ),
  );
}
