import 'package:flutter/material.dart';

/// Colores de marca (fijos). Los colores que cambian con el tema viven en
/// [SpectrumPalette] y se leen con `context.palette`.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF8B5CF6);
  static const Color pink = Color(0xFFFF3FAE);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color orange = Color(0xFFF59E0B);

  /// Colores de acento seleccionables (mismo orden que el mockup de Apariencia).
  static const List<Color> accents = [primary, pink, cyan, orange];
  static const List<String> accentNames = ['Violeta', 'Rosa', 'Cian', 'Naranja'];

  /// Segundo color del degradado para cada acento.
  static const List<Color> accentCompanions = [pink, primary, primary, pink];

  /// Degradados de los avatares y teselas (se elige uno por nombre).
  static const List<LinearGradient> avatarGradients = [
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF3FAE), Color(0xFF8B5CF6)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF22D3EE), Color(0xFF8B5CF6)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF472B6), Color(0xFF5B21B6)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF8B5CF6), Color(0xFF22D3EE)],
    ),
  ];

  static LinearGradient gradientFor(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return avatarGradients[hash % avatarGradients.length];
  }
}

/// Paleta dependiente del tema (claro/oscuro, acento, contraste).
@immutable
class SpectrumPalette extends ThemeExtension<SpectrumPalette> {
  const SpectrumPalette({
    required this.background,
    required this.backgroundGlow,
    required this.surface,
    required this.field,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.highlight,
    required this.danger,
    required this.accent,
    required this.accentAlt,
    required this.onAccent,
    required this.highContrast,
  });

  final Color background;
  final Color backgroundGlow;
  final Color surface;
  final Color field;
  final Color text;
  final Color textMuted;
  final Color border;

  /// Color para textos/números destacados (cian en oscuro, verde azulado en claro).
  final Color highlight;
  final Color danger;
  final Color accent;
  final Color accentAlt;
  final Color onAccent;
  final bool highContrast;

  LinearGradient get gradient => LinearGradient(colors: [accent, accentAlt]);

  static const SpectrumPalette fallback = SpectrumPalette(
    background: Color(0xFF0A0613),
    backgroundGlow: Color(0xFF3B1478),
    surface: Color(0xFF1A1230),
    field: Color(0xFF241B3F),
    text: Color(0xFFF5F0FF),
    textMuted: Color(0xFFB8A9D9),
    border: Color(0x00000000),
    highlight: Color(0xFF22D3EE),
    danger: Color(0xFFFF3FAE),
    accent: Color(0xFF8B5CF6),
    accentAlt: Color(0xFFFF3FAE),
    onAccent: Colors.white,
    highContrast: false,
  );

  factory SpectrumPalette.build({
    required Brightness brightness,
    required Color accent,
    required Color accentAlt,
    bool highContrast = false,
  }) {
    final dark = brightness == Brightness.dark;
    final onAccent = accent.computeLuminance() > 0.4
        ? const Color(0xFF0A0613)
        : Colors.white;
    if (dark) {
      return SpectrumPalette(
        background: const Color(0xFF0A0613),
        backgroundGlow: const Color(0xFF3B1478),
        surface: const Color(0xFF1A1230),
        field: const Color(0xFF241B3F),
        text: const Color(0xFFF5F0FF),
        textMuted:
            highContrast ? const Color(0xFFE4DBFF) : const Color(0xFFB8A9D9),
        border:
            highContrast ? const Color(0xFF9D90C7) : const Color(0x00000000),
        highlight: const Color(0xFF22D3EE),
        danger: const Color(0xFFFF3FAE),
        accent: accent,
        accentAlt: accentAlt,
        onAccent: onAccent,
        highContrast: highContrast,
      );
    }
    return SpectrumPalette(
      background: const Color(0xFFF7F4FF),
      backgroundGlow: const Color(0xFFE2D5FF),
      surface: const Color(0xFFFFFFFF),
      field: const Color(0xFFEDE7FB),
      text: const Color(0xFF1B1030),
      textMuted:
          highContrast ? const Color(0xFF2E2552) : const Color(0xFF5E5280),
      border: highContrast ? const Color(0xFF4A3F78) : const Color(0x228B5CF6),
      highlight: const Color(0xFF0E7490),
      danger: const Color(0xFFD6168F),
      accent: accent,
      accentAlt: accentAlt,
      onAccent: onAccent,
      highContrast: highContrast,
    );
  }

  @override
  SpectrumPalette copyWith({
    Color? background,
    Color? backgroundGlow,
    Color? surface,
    Color? field,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? highlight,
    Color? danger,
    Color? accent,
    Color? accentAlt,
    Color? onAccent,
    bool? highContrast,
  }) {
    return SpectrumPalette(
      background: background ?? this.background,
      backgroundGlow: backgroundGlow ?? this.backgroundGlow,
      surface: surface ?? this.surface,
      field: field ?? this.field,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      highlight: highlight ?? this.highlight,
      danger: danger ?? this.danger,
      accent: accent ?? this.accent,
      accentAlt: accentAlt ?? this.accentAlt,
      onAccent: onAccent ?? this.onAccent,
      highContrast: highContrast ?? this.highContrast,
    );
  }

  @override
  SpectrumPalette lerp(ThemeExtension<SpectrumPalette>? other, double t) {
    if (other is! SpectrumPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return SpectrumPalette(
      background: mix(background, other.background),
      backgroundGlow: mix(backgroundGlow, other.backgroundGlow),
      surface: mix(surface, other.surface),
      field: mix(field, other.field),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      border: mix(border, other.border),
      highlight: mix(highlight, other.highlight),
      danger: mix(danger, other.danger),
      accent: mix(accent, other.accent),
      accentAlt: mix(accentAlt, other.accentAlt),
      onAccent: mix(onAccent, other.onAccent),
      highContrast: t < 0.5 ? highContrast : other.highContrast,
    );
  }
}

extension PaletteContext on BuildContext {
  SpectrumPalette get palette =>
      Theme.of(this).extension<SpectrumPalette>() ?? SpectrumPalette.fallback;
}

class AppTheme {
  AppTheme._();

  static ThemeData build({
    required Brightness brightness,
    int accentIndex = 0,
    bool highContrast = false,
  }) {
    final index = (accentIndex < 0 || accentIndex >= AppColors.accents.length)
        ? 0
        : accentIndex;
    final p = SpectrumPalette.build(
      brightness: brightness,
      accent: AppColors.accents[index],
      accentAlt: AppColors.accentCompanions[index],
      highContrast: highContrast,
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: brightness,
    ).copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.highlight,
      error: p.danger,
      surface: p.surface,
      onSurface: p.text,
    );

    final baseText =
        ThemeData(brightness: brightness, useMaterial3: true).textTheme;

    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      textTheme: baseText.apply(bodyColor: p.text, displayColor: p.text),
      extensions: <ThemeExtension<dynamic>>[p],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: p.text,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.field,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: border(p.highContrast ? p.border : Colors.transparent),
        enabledBorder: border(p.highContrast ? p.border : Colors.transparent),
        focusedBorder: border(p.accent),
        errorBorder: border(p.danger),
        focusedErrorBorder: border(p.danger),
        hintStyle: TextStyle(color: p.textMuted),
        labelStyle: TextStyle(color: p.textMuted),
        helperStyle: TextStyle(color: p.textMuted),
        errorStyle: TextStyle(color: p.danger),
        errorMaxLines: 2,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : p.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (states) =>
              states.contains(WidgetState.selected) ? p.accent : p.field,
        ),
        trackOutlineColor: WidgetStateProperty.all<Color?>(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (states) => states.contains(WidgetState.selected)
              ? p.accent
              : Colors.transparent,
        ),
        checkColor: WidgetStateProperty.all<Color?>(p.onAccent),
        side: BorderSide(color: p.textMuted, width: 1.5),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.accent,
        inactiveTrackColor: p.field,
        thumbColor: Colors.white,
        overlayColor: p.accent.withAlpha(40),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        circularTrackColor: p.field,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.highlight),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF2E2350),
        contentTextStyle: TextStyle(color: Colors.white),
        actionTextColor: AppColors.cyan,
      ),
    );
  }
}
