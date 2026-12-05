class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Falta confirmar el correo: se pide el código de 6 dígitos que se envió.
class EmailConfirmationRequired extends AuthException {
  const EmailConfirmationRequired(this.email)
      : super('Confirma tu correo para continuar');

  final String email;
}

/// La cuenta tiene verificación en dos pasos: falta el código de la app.
class MfaRequired extends AuthException {
  const MfaRequired(this.factorId) : super('Ingresa tu código de verificación');

  final String factorId;
}
