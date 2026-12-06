// Importa los widgets y clases principales de Flutter.
import 'package:flutter/material.dart';

/// Contiene los colores corporativos de la aplicación.
///
/// Estos colores son fijos y no cambian entre modo claro u oscuro.
///
/// Los colores dependientes del tema se encuentran en
/// [SpectrumPalette] y pueden obtenerse mediante:
///
/// ```dart
/// context.palette
/// ```
class AppColors {
  // Constructor privado para evitar instancias.
  AppColors._();

  /// Color principal de la marca.
  static const Color primary = Color(0xFF8B5CF6);

  /// Color rosa corporativo.
  static const Color pink = Color(0xFFFF3FAE);

  /// Color cian corporativo.
  static const Color cyan = Color(0xFF22D3EE);

  /// Color naranja corporativo.
  static const Color orange = Color(0xFFF59E0B);

  /// Colores de acento que el usuario puede elegir
  /// desde la configuración de apariencia.
  static const List<Color> accents = [
    primary,
    pink,
    cyan,
    orange,
  ];

  /// Nombre mostrado para cada color de acento.
  static const List<String> accentNames = [
    'Violeta',
    'Rosa',
    'Cian',
    'Naranja',
  ];

  /// Color secundario utilizado para generar degradados
  /// asociados a cada color de acento.
  static const List<Color> accentCompanions = [
    pink,
    primary,
    primary,
    pink,
  ];

  /// Colección de degradados utilizados en:
  /// - Avatares
  /// - Tarjetas
  /// - Elementos decorativos
  static const List<LinearGradient> avatarGradients = [
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFFF3FAE),
        Color(0xFF8B5CF6),
      ],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF22D3EE),
        Color(0xFF8B5CF6),
      ],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFF472B6),
        Color(0xFF5B21B6),
      ],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF8B5CF6),
        Color(0xFF22D3EE),
      ],
    ),
  ];

  /// Devuelve un degradado consistente a partir de una semilla.
  ///
  /// Generalmente se utiliza para que un usuario conserve
  /// siempre el mismo color visual basado en su nombre o ID.
  static LinearGradient gradientFor(String seed) {
    var hash = 0;

    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }

    return avatarGradients[
        hash % avatarGradients.length];
  }
}

/// Paleta dinámica de colores que depende:
/// - Del tema (claro u oscuro)
/// - Del color de acento elegido
/// - Del modo de alto contraste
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

  /// Color principal de fondo.
  final Color background;

  /// Resplandor decorativo del fondo.
  final Color backgroundGlow;

  /// Color de tarjetas y superficies.
  final Color surface;

  /// Fondo de campos de texto.
  final Color field;

  /// Color principal del texto.
  final Color text;

  /// Texto secundario o menos importante.
  final Color textMuted;

  /// Color de bordes.
  final Color border;

  /// Color utilizado para resaltar datos importantes.
  final Color highlight;

  /// Color asociado a errores y acciones peligrosas.
  final Color danger;

  /// Color de acento elegido.
  final Color accent;

  /// Segundo color del gradiente principal.
  final Color accentAlt;

  /// Color del texto mostrado encima del acento.
  final Color onAccent;

  /// Indica si está activo el alto contraste.
  final bool highContrast;

  /// Gradiente principal generado a partir
  /// de los colores de acento.
  LinearGradient get gradient =>
      LinearGradient(
        colors: [accent, accentAlt],
      );

  /// Paleta de respaldo utilizada cuando
  /// no existe una configuración activa.
  static const SpectrumPalette fallback =
      SpectrumPalette(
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

  /// Genera una paleta según la configuración seleccionada.
  factory SpectrumPalette.build({
    required Brightness brightness,
    required Color accent,
    required Color accentAlt,
    bool highContrast = false,
  }) {
    final dark = brightness == Brightness.dark;

    // Determina automáticamente si el texto
    // del botón debe ser negro o blanco.
    final onAccent =
        accent.computeLuminance() > 0.4
            ? const Color(0xFF0A0613)
            : Colors.white;

    if (dark) {
      return SpectrumPalette(
        background: const Color(0xFF0A0613),
        backgroundGlow: const Color(0xFF3B1478),
        surface: const Color(0xFF1A1230),
        field: const Color(0xFF241B3F),
        text: const Color(0xFFF5F0FF),
        textMuted: highContrast
            ? const Color(0xFFE4DBFF)
            : const Color(0xFFB8A9D9),
        border: highContrast
            ? const Color(0xFF9D90C7)
            : const Color(0x00000000),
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
      textMuted: highContrast
          ? const Color(0xFF2E2552)
          : const Color(0xFF5E5280),
      border: highContrast
          ? const Color(0xFF4A3F78)
          : const Color(0x228B5CF6),
      highlight: const Color(0xFF0E7490),
      danger: const Color(0xFFD6168F),
      accent: accent,
      accentAlt: accentAlt,
      onAccent: onAccent,
      highContrast: highContrast,
    );
  }

  /// Crea una copia modificada de la paleta actual.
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

  /// Interpola dos paletas para animaciones
  /// de transición entre temas.
  @override
  SpectrumPalette lerp(
    ThemeExtension<SpectrumPalette>? other,
    double t,
  ) {
    if (other is! SpectrumPalette) {
      return this;
    }

    Color mix(Color a, Color b) =>
        Color.lerp(a, b, t) ?? a;

    return SpectrumPalette(
      background: mix(background, other.background),
      backgroundGlow:
          mix(backgroundGlow, other.backgroundGlow),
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
      highContrast: t < 0.5
          ? highContrast
          : other.highContrast,
    );
  }
}

/// Extensión que permite acceder fácilmente a la paleta:
///
/// ```dart
/// context.palette
/// ```
extension PaletteContext on BuildContext {
  SpectrumPalette get palette =>
      Theme.of(this)
          .extension<SpectrumPalette>() ??
      SpectrumPalette.fallback;
}

/// Generador del tema general de la aplicación.
class AppTheme {
  AppTheme._();

  /// Construye un ThemeData completo para Flutter.
  static ThemeData build({
    required Brightness brightness,
    int accentIndex = 0,
    bool highContrast = false,
  }) {
    // Validación del índice seleccionado.
    final index = (accentIndex < 0 ||
            accentIndex >= AppColors.accents.length)
        ? 0
        : accentIndex;

    // Genera la paleta activa.
    final p = SpectrumPalette.build(
      brightness: brightness,
      accent: AppColors.accents[index],
      accentAlt: AppColors.accentCompanions[index],
      highContrast: highContrast,
    );

    // Genera el esquema de colores Material.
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
        ThemeData(
          brightness: brightness,
          useMaterial3: true,
        ).textTheme;

    // Constructor reutilizable para bordes.
    OutlineInputBorder border(Color color) =>
        OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(16),
          borderSide:
              BorderSide(color: color),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      textTheme: baseText.apply(
        bodyColor: p.text,
        displayColor: p.text,
      ),

      // Registra la paleta personalizada.
      extensions: <ThemeExtension<dynamic>>[
        p,
      ],

      // Configuración del AppBar.
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: p.text,
      ),

      // Configuración de campos de texto.
      inputDecorationTheme:
          InputDecorationTheme(
        filled: true,
        fillColor: p.field,
        contentPadding:
            const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
        border: border(
          p.highContrast
              ? p.border
              : Colors.transparent,
        ),
        enabledBorder: border(
          p.highContrast
              ? p.border
              : Colors.transparent,
        ),
        focusedBorder: border(p.accent),
        errorBorder: border(p.danger),
        focusedErrorBorder:
            border(p.danger),
      ),

      // Configuración de switches.
      switchTheme: SwitchThemeData(),

      // Configuración de checkboxes.
      checkboxTheme: CheckboxThemeData(),

      // Configuración de sliders.
      sliderTheme: SliderThemeData(),

      // Indicadores de progreso.
      progressIndicatorTheme:
          ProgressIndicatorThemeData(
        color: p.accent,
      ),

      // Botones de texto.
      textButtonTheme:
          TextButtonThemeData(),

      // Botones rellenos.
      filledButtonTheme:
          FilledButtonThemeData(),

      // Botones con borde.
      outlinedButtonTheme:
          OutlinedButtonThemeData(),

      // Configuración de SnackBars.
      snackBarTheme:
          const SnackBarThemeData(
        behavior:
            SnackBarBehavior.floating,
        backgroundColor:
            Color(0xFF2E2350),
        contentTextStyle:
            TextStyle(color: Colors.white),
      ),
    );
  }
}
