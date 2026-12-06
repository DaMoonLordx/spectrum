/// Utilidades para formatear textos, fechas, horas y nombres.
///
/// No depende de paquetes externos como `intl`,
/// por lo que funciona de forma ligera y consistente
/// en toda la aplicación.
class Formatters {
  // Constructor privado para impedir instancias.
  Formatters._();

  /// Formatea números separando los miles con punto.
  ///
  /// Ejemplos:
  /// 1240 → "1.240"
  /// 1500000 → "1.500.000"
  static String points(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;

      buffer.write(digits[i]);

      // Inserta un punto cada tres cifras.
      if (remaining > 1 && remaining % 3 == 1) {
        buffer.write('.');
      }
    }

    return value < 0
        ? '-$buffer'
        : buffer.toString();
  }

  /// Devuelve un número con dos dígitos.
  ///
  /// Ejemplos:
  /// 1 → "01"
  /// 9 → "09"
  /// 12 → "12"
  static String _two(int n) =>
      n.toString().padLeft(2, '0');

  /// Formatea una fecha como:
  ///
  /// dd / MM / yyyy
  ///
  /// Ejemplo:
  /// 14 / 05 / 2005
  static String date(DateTime d) =>
      '${_two(d.day)} / ${_two(d.month)} / ${d.year}';

  /// Genera una clave estable para comparar días.
  ///
  /// Formato:
  /// yyyy-MM-dd
  ///
  /// Ejemplo:
  /// 2026-12-06
  static String dayKey(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)}';

  /// Convierte una cantidad de minutos a formato horario.
  ///
  /// Ejemplo:
  /// 1320 → "22:00"
  static String minutesToClock(int minutes) {
    final m = minutes % (24 * 60);

    return '${_two(m ~/ 60)}:${_two(m % 60)}';
  }

  /// Devuelve un texto relativo indicando cuánto tiempo ha pasado.
  ///
  /// Ejemplos:
  /// - hace un momento
  /// - hace 15 min
  /// - hace 3 h
  /// - hace 8 días
  /// - hace 2 meses
  /// - hace 1 año
  static String timeAgo(
    DateTime date, {
    DateTime? now,
  }) {
    final diff =
        (now ?? DateTime.now()).difference(date);

    if (diff.inMinutes < 1) {
      return 'hace un momento';
    }

    if (diff.inMinutes < 60) {
      return 'hace ${diff.inMinutes} min';
    }

    if (diff.inHours < 24) {
      return 'hace ${diff.inHours} h';
    }

    if (diff.inDays < 30) {
      final d = diff.inDays;

      return d == 1
          ? 'hace 1 día'
          : 'hace $d días';
    }

    if (diff.inDays < 365) {
      final m = diff.inDays ~/ 30;

      return m == 1
          ? 'hace 1 mes'
          : 'hace $m meses';
    }

    final y = diff.inDays ~/ 365;

    return y == 1
        ? 'hace 1 año'
        : 'hace $y años';
  }

  /// Tabla de sustitución para eliminar acentos
  /// y caracteres especiales comunes.
  static const Map<String, String> _accents = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };

  /// Sugiere un nombre de usuario a partir de un nombre completo.
  ///
  /// Ejemplos:
  /// "Valeria Montes" → "valeria.m"
  /// "José Pérez" → "jose.p"
  /// "Ana" → "ana"
  static String suggestUsername(String fullName) {

    /// Limpia el texto:
    /// - Convierte a minúsculas.
    /// - Elimina acentos.
    /// - Conserva únicamente letras y números.
    String clean(String s) {
      final buffer = StringBuffer();

      for (final ch in s.toLowerCase().split('')) {
        final mapped = _accents[ch] ?? ch;

        if (RegExp(r'[a-z0-9]').hasMatch(mapped)) {
          buffer.write(mapped);
        }
      }

      return buffer.toString();
    }

    // Divide el nombre completo en palabras.
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .map(clean)
        .where((p) => p.isNotEmpty)
        .toList();

    // Si no hay texto válido.
    if (parts.isEmpty) {
      return 'usuario';
    }

    // Si solo existe una palabra.
    if (parts.length == 1) {
      return parts.first.length < 3
          ? '${parts.first}.sp'
          : parts.first;
    }

    // Primera palabra + inicial de la segunda.
    return '${parts.first}.${parts[1][0]}';
  }
}
