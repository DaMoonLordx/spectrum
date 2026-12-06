/// Clase que agrupa todas las validaciones reutilizables de la aplicación.
///
/// Cada método devuelve:
/// - `null` cuando el valor es válido.
/// - Un mensaje de error cuando la validación falla.
class Validators {
  // Constructor privado para evitar instancias.
  Validators._();

  /// Expresión regular para validar correos electrónicos.
  static final RegExp _emailRegex =
      RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  /// Valida que un campo obligatorio no esté vacío.
  ///
  /// Ejemplos:
  /// - "" → error
  /// - "Juan" → válido
  static String? requiredField(
    String? value, {
    String field = 'Este campo',
  }) {
    if (value == null || value.trim().isEmpty) {
      return '$field es obligatorio';
    }
    return null;
  }

  /// Valida un correo electrónico.
  ///
  /// Comprueba:
  /// - Que exista texto.
  /// - Que tenga formato de email válido.
  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Ingresa tu correo electrónico';
    }

    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Ingresa un correo válido';
    }

    return null;
  }

  /// Valida una contraseña.
  ///
  /// Reglas:
  /// - Mínimo 8 caracteres.
  /// - Al menos un número.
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

  /// Valida la confirmación de contraseña.
  ///
  /// Debe coincidir exactamente con la contraseña original.
  static String? confirmPassword(
    String? value,
    String original,
  ) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu contraseña';
    }

    if (value != original) {
      return 'Las contraseñas no coinciden';
    }

    return null;
  }

  /// Valida una longitud mínima de caracteres.
  static String? minLength(
    String? value,
    int min, {
    String field = 'Este campo',
  }) {
    if (value == null ||
        value.trim().length < min) {
      return '$field debe tener al menos $min caracteres';
    }

    return null;
  }

  // ===========================================================================
  // Validaciones específicas de Spectrum
  // ===========================================================================

  /// Edad mínima permitida en la plataforma.
  static const int minAge = 18;

  /// Calcula la edad exacta a partir de la fecha de nacimiento.
  static int ageFrom(
    DateTime birth,
    DateTime now,
  ) {
    var age = now.year - birth.year;

    final hadBirthday =
        now.month > birth.month ||
        (now.month == birth.month &&
            now.day >= birth.day);

    if (!hadBirthday) {
      age--;
    }

    return age;
  }

  /// Valida que el usuario sea mayor de edad.
  ///
  /// Requisitos:
  /// - Fecha obligatoria.
  /// - Fecha válida.
  /// - Edad mínima de 18 años.
  static String? adult(
    DateTime? birth, {
    DateTime? now,
  }) {
    if (birth == null) {
      return 'Selecciona tu fecha de nacimiento';
    }

    final today = now ?? DateTime.now();

    if (birth.isAfter(today)) {
      return 'La fecha no es válida';
    }

    if (ageFrom(birth, today) < minAge) {
      return 'Debes ser mayor de 18 años';
    }

    return null;
  }

  /// Valida el nombre completo.
  ///
  /// Requisitos:
  /// - Obligatorio.
  /// - Entre 2 y 40 caracteres.
  static String? fullName(String? value) {
    final v = (value ?? '').trim();

    if (v.isEmpty) {
      return 'El nombre es obligatorio';
    }

    if (v.length < 2) {
      return 'El nombre es demasiado corto';
    }

    if (v.length > 40) {
      return 'Máximo 40 caracteres';
    }

    return null;
  }

  /// Valida una edad ingresada manualmente.
  static String? age(String? value) {
    final n = int.tryParse(
      (value ?? '').trim(),
    );

    if (n == null) {
      return 'Ingresa tu edad';
    }

    if (n < minAge) {
      return 'Debes ser mayor de 18 años';
    }

    if (n > 99) {
      return 'Ingresa una edad válida';
    }

    return null;
  }

  /// Valida nombres de usuario.
  ///
  /// Reglas:
  /// - Entre 3 y 20 caracteres.
  /// - Solo letras minúsculas.
  /// - Números.
  /// - Punto (.).
  /// - Guion bajo (_).
  ///
  /// El símbolo @ al inicio es ignorado.
  static String? username(String? value) {
    final v = (value ?? '')
        .trim()
        .replaceFirst(
          RegExp(r'^@'),
          '',
        );

    if (v.isEmpty) {
      return 'El nombre de usuario es obligatorio';
    }

    if (!RegExp(
      r'^[a-z0-9._]{3,20}$',
    ).hasMatch(v)) {
      return 'Usa 3 a 20 caracteres: minúsculas, números, punto o guion bajo';
    }

    return null;
  }

  /// Valida un número telefónico opcional.
  ///
  /// Reglas:
  /// - Vacío es válido.
  /// - Debe contener entre 10 y 15 dígitos.
  /// - Solo permite números, espacios y un "+" inicial.
  static String? phoneOptional(String? value) {
    final v = (value ?? '').trim();

    if (v.isEmpty) {
      return null;
    }

    final digits = v.replaceAll(
      RegExp(r'\D'),
      '',
    );

    final onlyAllowed = RegExp(
      r'^\+?[0-9 ]+$',
    ).hasMatch(v);

    if (!onlyAllowed ||
        digits.length < 10 ||
        digits.length > 15) {
      return 'Ingresa un teléfono válido (10 a 15 dígitos)';
    }

    return null;
  }

  /// Valida la biografía o descripción personal.
  ///
  /// Requisitos:
  /// - Mínimo 10 caracteres.
  /// - Máximo 120 caracteres.
  static String? bio(String? value) {
    final v = (value ?? '').trim();

    if (v.length < 10) {
      return 'La descripción debe tener al menos 10 caracteres';
    }

    if (v.length > 120) {
      return 'Máximo 120 caracteres';
    }

    return null;
  }

  /// Valida el nombre de ciudad o ubicación.
  ///
  /// Solo controla la longitud máxima.
  static String? city(String? value) {
    final v = (value ?? '').trim();

    if (v.length > 120) {
      return 'Máximo 120 caracteres';
    }

    return null;
  }

  /// Verifica que las opciones de una pregunta
  /// no estén repetidas.
  ///
  /// Ignora diferencias de:
  /// - Mayúsculas/minúsculas.
  /// - Espacios al inicio o final.
  ///
  /// Ejemplo:
  /// - "Rock" y "rock" → inválido.
  static String? distinctOptions(
    List<String> options,
  ) {
    final seen = <String>{};

    for (final o in options) {
      final normalized =
          o.trim().toLowerCase();

      if (!seen.add(normalized)) {
        return 'Las opciones no pueden repetirse';
      }
    }

    return null;
  }
}
