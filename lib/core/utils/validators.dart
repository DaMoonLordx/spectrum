class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  static String? requiredField(String? value, {String field = 'Este campo'}) {
    if (value == null || value.trim().isEmpty) {
      return '$field es obligatorio';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Ingresa tu correo electrónico';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Ingresa un correo válido';
    }
    return null;
  }

  /// Regla del mockup: mínimo 8 caracteres y al menos un número.
  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Ingresa tu contraseña';
    }
    if (value.length < 8) {
      return 'Mínimo 8 caracteres';
    }
    if (!RegExp(r'\d').hasMatch(value)) {
      return 'Debe incluir al menos un número';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu contraseña';
    }
    if (value != original) {
      return 'Las contraseñas no coinciden';
    }
    return null;
  }

  static String? minLength(String? value, int min,
      {String field = 'Este campo'}) {
    if (value == null || value.trim().length < min) {
      return '$field debe tener al menos $min caracteres';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Validaciones del dominio de Spectrum
  // ---------------------------------------------------------------------------

  static const int minAge = 18;

  static int ageFrom(DateTime birth, DateTime now) {
    var age = now.year - birth.year;
    final hadBirthday = now.month > birth.month ||
        (now.month == birth.month && now.day >= birth.day);
    if (!hadBirthday) age--;
    return age;
  }

  /// Fecha de nacimiento: obligatoria y mayor de 18 años.
  static String? adult(DateTime? birth, {DateTime? now}) {
    if (birth == null) return 'Selecciona tu fecha de nacimiento';
    final today = now ?? DateTime.now();
    if (birth.isAfter(today)) return 'La fecha no es válida';
    if (ageFrom(birth, today) < minAge) return 'Debes ser mayor de 18 años';
    return null;
  }

  static String? fullName(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'El nombre es obligatorio';
    if (v.length < 2) return 'El nombre es demasiado corto';
    if (v.length > 40) return 'Máximo 40 caracteres';
    return null;
  }

  static String? age(String? value) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null) return 'Ingresa tu edad';
    if (n < minAge) return 'Debes ser mayor de 18 años';
    if (n > 99) return 'Ingresa una edad válida';
    return null;
  }

  static String? username(String? value) {
    final v = (value ?? '').trim().replaceFirst(RegExp(r'^@'), '');
    if (v.isEmpty) return 'El nombre de usuario es obligatorio';
    if (!RegExp(r'^[a-z0-9._]{3,20}$').hasMatch(v)) {
      return 'Usa 3 a 20 caracteres: minúsculas, números, punto o guion bajo';
    }
    return null;
  }

  /// Teléfono opcional: vacío es válido; si hay texto debe tener 10-15 dígitos.
  static String? phoneOptional(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    final digits = v.replaceAll(RegExp(r'\D'), '');
    final onlyAllowed = RegExp(r'^\+?[0-9 ]+$').hasMatch(v);
    if (!onlyAllowed || digits.length < 10 || digits.length > 15) {
      return 'Ingresa un teléfono válido (10 a 15 dígitos)';
    }
    return null;
  }

  static String? bio(String? value) {
    final v = (value ?? '').trim();
    if (v.length < 10) {
      return 'La descripción debe tener al menos 10 caracteres';
    }
    if (v.length > 120) return 'Máximo 120 caracteres';
    return null;
  }

  static String? city(String? value) {
    final v = (value ?? '').trim();
    if (v.length > 120) return 'Máximo 120 caracteres';
    return null;
  }

  /// Las opciones de una pregunta no pueden repetirse.
  static String? distinctOptions(List<String> options) {
    final seen = <String>{};
    for (final o in options) {
      if (!seen.add(o.trim().toLowerCase())) {
        return 'Las opciones no pueden repetirse';
      }
    }
    return null;
  }
}
