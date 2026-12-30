import 'package:material_ui/material_ui.dart';

/// Palet semantik Keman Tracker (Dark: Obsidian & Brass, Light: Parchment & Deep Bronze).
@immutable
class KemanPalette extends ThemeExtension<KemanPalette> {
  const KemanPalette({
    required this.canvas,
    required this.surface,
    required this.elevated,
    required this.input,
    required this.bannerBg,
    required this.bannerText,
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentHover,
    required this.accentInk,
    required this.accentSoft,
    required this.accentTextLight,
    required this.danger,
    required this.dangerBg,
    required this.dangerSolid,
    required this.dangerBorder,
    required this.dangerText,
    required this.success,
    required this.successBg,
    required this.successBorder,
    required this.successText,
    required this.warningBg,
    required this.warningText,
    required this.notesText,
    required this.codeText,
    required this.chartGlowTop,
    required this.chartGlowBottom,
    required this.chartBaseline,
    required this.chartGuide,
    required this.chartActiveHalo,
    required this.headerGlow,
    required this.bowMarkBg,
    required this.bowMarkBorder,
    required this.bowMarkString,
  });

  final Color canvas;
  final Color surface;
  final Color elevated;
  final Color input;
  final Color bannerBg;
  final Color bannerText;

  final Color borderSubtle;
  final Color borderStrong;
  final Color borderAccent;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  final Color accent;
  final Color accentHover;
  final Color accentInk;
  final Color accentSoft;
  final Color accentTextLight;

  final Color danger;
  final Color dangerBg;
  final Color dangerSolid;
  final Color dangerBorder;
  final Color dangerText;

  final Color success;
  final Color successBg;
  final Color successBorder;
  final Color successText;

  final Color warningBg;
  final Color warningText;
  final Color notesText;
  final Color codeText;

  final Color chartGlowTop;
  final Color chartGlowBottom;
  final Color chartBaseline;
  final Color chartGuide;
  final Color chartActiveHalo;
  final Color headerGlow;

  final Color bowMarkBg;
  final Color bowMarkBorder;
  final Color bowMarkString;

  /// Warm Obsidian & Ottoman Brass (default dark mode).
  static const KemanPalette dark = KemanPalette(
    canvas: Color(0xFF11110F),
    surface: Color(0xFF191815),
    elevated: Color(0xFF22211C),
    input: Color(0xFF141310),
    bannerBg: Color(0x18D4A259),
    bannerText: Color(0xFFE8CFA3),
    borderSubtle: Color(0x17ECE8DF),
    borderStrong: Color(0x2AECE8DF),
    borderAccent: Color(0x61D4A259),
    textPrimary: Color(0xFFECE8DF),
    textSecondary: Color(0xFFA8A296),
    textMuted: Color(0xFF7E786D),
    accent: Color(0xFFD4A259),
    accentHover: Color(0xFFE2B46D),
    accentInk: Color(0xFF17130C),
    accentSoft: Color(0x24D4A259),
    accentTextLight: Color(0xFFF0D7AC),
    danger: Color(0xFFDF7D72),
    dangerBg: Color(0x24CF6B5F),
    dangerSolid: Color(0xFFB64E42),
    dangerBorder: Color(0x66CF6B5F),
    dangerText: Color(0xFFF3B5AD),
    success: Color(0xFF7AB490),
    successBg: Color(0x2473A987),
    successBorder: Color(0x6673A987),
    successText: Color(0xFFC2E2CD),
    warningBg: Color(0xFF241F15),
    warningText: Color(0xFFE6BE78),
    notesText: Color(0xFFCFCAC0),
    codeText: Color(0xFFC9C3B8),
    chartGlowTop: Color(0x38D4A259),
    chartGlowBottom: Color(0x00D4A259),
    chartBaseline: Color(0x55D4A259),
    chartGuide: Color(0x40D4A259),
    chartActiveHalo: Color(0x30D4A259),
    headerGlow: Color(0x16D4A259),
    bowMarkBg: Color(0xFF1D1B17),
    bowMarkBorder: Color(0x73D4A259),
    bowMarkString: Color(0x8CECE8DF),
  );

  /// Warm Parchment & Deep Bronze (light mode).
  static const KemanPalette light = KemanPalette(
    canvas: Color(0xFFF7F3EB),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFEFEAE0),
    input: Color(0xFFF3EFE6),
    bannerBg: Color(0x1C966820),
    bannerText: Color(0xFF5E3E0D),
    borderSubtle: Color(0x1A1F1C17),
    borderStrong: Color(0x331F1C17),
    borderAccent: Color(0x61966820),
    textPrimary: Color(0xFF1F1C17),
    textSecondary: Color(0xFF5A5347),
    textMuted: Color(0xFF787062),
    accent: Color(0xFF966820),
    accentHover: Color(0xFF7F5618),
    accentInk: Color(0xFFFFFFFF),
    accentSoft: Color(0x24966820),
    accentTextLight: Color(0xFF6B4710),
    danger: Color(0xFFB33A2E),
    dangerBg: Color(0x1CB33A2E),
    dangerSolid: Color(0xFFB33A2E),
    dangerBorder: Color(0x59B33A2E),
    dangerText: Color(0xFF7D2017),
    success: Color(0xFF246D47),
    successBg: Color(0x1C246D47),
    successBorder: Color(0x59246D47),
    successText: Color(0xFF195234),
    warningBg: Color(0x1F966820),
    warningText: Color(0xFF6B4710),
    notesText: Color(0xFF363129),
    codeText: Color(0xFF3A342B),
    chartGlowTop: Color(0x36966820),
    chartGlowBottom: Color(0x00966820),
    chartBaseline: Color(0x59966820),
    chartGuide: Color(0x45966820),
    chartActiveHalo: Color(0x2E966820),
    headerGlow: Color(0x14966820),
    bowMarkBg: Color(0xFFF3ECE0),
    bowMarkBorder: Color(0x80966820),
    bowMarkString: Color(0x991F1C17),
  );

  static KemanPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<KemanPalette>() ??
        (theme.brightness == Brightness.light ? light : dark);
  }

  @override
  KemanPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? elevated,
    Color? input,
    Color? bannerBg,
    Color? bannerText,
    Color? borderSubtle,
    Color? borderStrong,
    Color? borderAccent,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentHover,
    Color? accentInk,
    Color? accentSoft,
    Color? accentTextLight,
    Color? danger,
    Color? dangerBg,
    Color? dangerSolid,
    Color? dangerBorder,
    Color? dangerText,
    Color? success,
    Color? successBg,
    Color? successBorder,
    Color? successText,
    Color? warningBg,
    Color? warningText,
    Color? notesText,
    Color? codeText,
    Color? chartGlowTop,
    Color? chartGlowBottom,
    Color? chartBaseline,
    Color? chartGuide,
    Color? chartActiveHalo,
    Color? headerGlow,
    Color? bowMarkBg,
    Color? bowMarkBorder,
    Color? bowMarkString,
  }) {
    return KemanPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      elevated: elevated ?? this.elevated,
      input: input ?? this.input,
      bannerBg: bannerBg ?? this.bannerBg,
      bannerText: bannerText ?? this.bannerText,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      borderAccent: borderAccent ?? this.borderAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      accentInk: accentInk ?? this.accentInk,
      accentSoft: accentSoft ?? this.accentSoft,
      accentTextLight: accentTextLight ?? this.accentTextLight,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerSolid: dangerSolid ?? this.dangerSolid,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      dangerText: dangerText ?? this.dangerText,
      success: success ?? this.success,
      successBg: successBg ?? this.successBg,
      successBorder: successBorder ?? this.successBorder,
      successText: successText ?? this.successText,
      warningBg: warningBg ?? this.warningBg,
      warningText: warningText ?? this.warningText,
      notesText: notesText ?? this.notesText,
      codeText: codeText ?? this.codeText,
      chartGlowTop: chartGlowTop ?? this.chartGlowTop,
      chartGlowBottom: chartGlowBottom ?? this.chartGlowBottom,
      chartBaseline: chartBaseline ?? this.chartBaseline,
      chartGuide: chartGuide ?? this.chartGuide,
      chartActiveHalo: chartActiveHalo ?? this.chartActiveHalo,
      headerGlow: headerGlow ?? this.headerGlow,
      bowMarkBg: bowMarkBg ?? this.bowMarkBg,
      bowMarkBorder: bowMarkBorder ?? this.bowMarkBorder,
      bowMarkString: bowMarkString ?? this.bowMarkString,
    );
  }

  @override
  KemanPalette lerp(covariant ThemeExtension<KemanPalette>? other, double t) {
    if (other is! KemanPalette) {
      return this;
    }
    return KemanPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      input: Color.lerp(input, other.input, t)!,
      bannerBg: Color.lerp(bannerBg, other.bannerBg, t)!,
      bannerText: Color.lerp(bannerText, other.bannerText, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      borderAccent: Color.lerp(borderAccent, other.borderAccent, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentHover: Color.lerp(accentHover, other.accentHover, t)!,
      accentInk: Color.lerp(accentInk, other.accentInk, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentTextLight: Color.lerp(accentTextLight, other.accentTextLight, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      dangerSolid: Color.lerp(dangerSolid, other.dangerSolid, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      success: Color.lerp(success, other.success, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      notesText: Color.lerp(notesText, other.notesText, t)!,
      codeText: Color.lerp(codeText, other.codeText, t)!,
      chartGlowTop: Color.lerp(chartGlowTop, other.chartGlowTop, t)!,
      chartGlowBottom: Color.lerp(chartGlowBottom, other.chartGlowBottom, t)!,
      chartBaseline: Color.lerp(chartBaseline, other.chartBaseline, t)!,
      chartGuide: Color.lerp(chartGuide, other.chartGuide, t)!,
      chartActiveHalo: Color.lerp(chartActiveHalo, other.chartActiveHalo, t)!,
      headerGlow: Color.lerp(headerGlow, other.headerGlow, t)!,
      bowMarkBg: Color.lerp(bowMarkBg, other.bowMarkBg, t)!,
      bowMarkBorder: Color.lerp(bowMarkBorder, other.bowMarkBorder, t)!,
      bowMarkString: Color.lerp(bowMarkString, other.bowMarkString, t)!,
    );
  }
}

/// Konstanta warna dark mode warisan untuk kompatibilitas referensi statis.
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

ThemeData buildKemanDarkTheme() => buildKemanTheme(brightness: Brightness.dark);

ThemeData buildKemanLightTheme() => buildKemanTheme(brightness: Brightness.light);

ThemeData buildKemanTheme({Brightness brightness = Brightness.dark}) {
  final isDark = brightness == Brightness.dark;
  final palette = isDark ? KemanPalette.dark : KemanPalette.light;

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: palette.accent,
    onPrimary: palette.accentInk,
    primaryContainer: palette.accentSoft,
    onPrimaryContainer: palette.accentTextLight,
    secondary: palette.accentHover,
    onSecondary: palette.accentInk,
    secondaryContainer: palette.elevated,
    onSecondaryContainer: palette.textPrimary,
    error: palette.danger,
    onError: isDark ? const Color(0xFF1B0A08) : Colors.white,
    surface: palette.surface,
    onSurface: palette.textPrimary,
    onSurfaceVariant: palette.textSecondary,
    outline: palette.borderStrong,
    outlineVariant: palette.borderSubtle,
    surfaceContainerLowest: palette.input,
    surfaceContainerLow: palette.surface,
    surfaceContainer: palette.surface,
    surfaceContainerHigh: palette.elevated,
    surfaceContainerHighest: palette.elevated,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.canvas,
    canvasColor: palette.canvas,
    dividerColor: palette.borderSubtle,
    fontFamilyFallback: const <String>['sans-serif'],
    extensions: <ThemeExtension<dynamic>>[palette],
    textTheme: TextTheme(
      titleLarge: TextStyle(
        color: palette.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        color: palette.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
      ),
      bodyMedium: TextStyle(
        color: palette.textPrimary,
        fontSize: 14,
        height: 1.45,
      ),
      bodySmall: TextStyle(
        color: palette.textSecondary,
        fontSize: 12.5,
        height: 1.4,
      ),
      labelMedium: TextStyle(
        color: palette.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.surface,
      foregroundColor: palette.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: palette.borderSubtle)),
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.borderSubtle),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 70,
      indicatorColor: palette.accentSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.borderAccent),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? palette.accentTextLight : palette.textSecondary,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? palette.accentTextLight : palette.textSecondary,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: palette.surface,
      elevation: 0,
      useIndicator: true,
      indicatorColor: palette.accentSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.borderAccent),
      ),
      selectedIconTheme: IconThemeData(color: palette.accentTextLight, size: 22),
      unselectedIconTheme: IconThemeData(color: palette.textSecondary, size: 22),
      selectedLabelTextStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: palette.accentTextLight,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
    ),
    navigationDrawerTheme: NavigationDrawerThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: palette.accentSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.borderAccent),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 20,
          color: selected ? palette.accentTextLight : palette.textSecondary,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 13.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? palette.accentTextLight : palette.textPrimary,
        );
      }),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.elevated,
      selectedColor: palette.accentSoft,
      disabledColor: palette.elevated,
      surfaceTintColor: Colors.transparent,
      side: BorderSide(color: palette.borderSubtle),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: palette.textSecondary,
      ),
      secondaryLabelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: palette.accentTextLight,
      ),
      checkmarkColor: palette.accentTextLight,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.accentSoft;
          }
          return palette.input;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.accentTextLight;
          }
          return palette.textSecondary;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          return BorderSide(
            color: states.contains(WidgetState.selected)
                ? palette.borderAccent
                : palette.borderSubtle,
          );
        }),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: palette.borderSubtle,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.input,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      hintStyle: TextStyle(color: palette.textMuted, fontSize: 13.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: palette.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: palette.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: palette.accent, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? const Color(0xFF25241E) : const Color(0xFF2B261E),
      contentTextStyle: const TextStyle(color: Color(0xFFECE8DF), fontSize: 13.5),
      actionTextColor: KemanPalette.dark.accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: palette.borderStrong),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.borderStrong),
      ),
    ),
  );
}
