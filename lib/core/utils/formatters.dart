/// Formatos de texto reutilizables (sin depender de `intl`).
class Formatters {
  Formatters._();

  /// 1240 → "1.240"
  static String points(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return value < 0 ? '-$buffer' : buffer.toString();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// 14 / 05 / 2005
  static String date(DateTime d) =>
      '${_two(d.day)} / ${_two(d.month)} / ${d.year}';

  /// yyyy-MM-dd (clave estable para comparar días).
  static String dayKey(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)}';

  /// 22:00
  static String minutesToClock(int minutes) {
    final m = minutes % (24 * 60);
    return '${_two(m ~/ 60)}:${_two(m % 60)}';
  }

  static String timeAgo(DateTime date, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(date);
    if (diff.inMinutes < 1) return 'hace un momento';
    if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'hace ${diff.inHours} h';
    if (diff.inDays < 30) {
      final d = diff.inDays;
      return d == 1 ? 'hace 1 día' : 'hace $d días';
    }
    if (diff.inDays < 365) {
      final m = diff.inDays ~/ 30;
      return m == 1 ? 'hace 1 mes' : 'hace $m meses';
    }
    final y = diff.inDays ~/ 365;
    return y == 1 ? 'hace 1 año' : 'hace $y años';
  }

  static const Map<String, String> _accents = {
    'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
  };

  /// "Valeria Montes" → "valeria.m"
  static String suggestUsername(String fullName) {
    String clean(String s) {
      final buffer = StringBuffer();
      for (final ch in s.toLowerCase().split('')) {
        final mapped = _accents[ch] ?? ch;
        if (RegExp(r'[a-z0-9]').hasMatch(mapped)) buffer.write(mapped);
      }
      return buffer.toString();
    }

    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .map(clean)
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'usuario';
    if (parts.length == 1) {
      return parts.first.length < 3 ? '${parts.first}.sp' : parts.first;
    }
    return '${parts.first}.${parts[1][0]}';
  }
}
