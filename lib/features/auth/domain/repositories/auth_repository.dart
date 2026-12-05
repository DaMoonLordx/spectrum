import '../entities/app_user.dart';
import '../entities/user_role.dart';

/// Contrato: la capa de dominio no sabe si los datos vienen de un mock,
/// de Firebase o de tu propia API.
abstract class AuthRepository {
  Future<AppUser> login({required String email, required String password});

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required DateTime birthDate,
  });

  Future<void> logout();

  /// Envía instrucciones para recuperar el acceso (si el correo existe).
  Future<void> recoverAccess(String email);

  /// Devuelve la sesión guardada (si existe y sigue siendo válida).
  Future<AppUser?> restoreSession();

  /// [mfaCode]: código de la app de verificación, si la cuenta tiene dos pasos.
  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    String? mfaCode,
  });

  // ---- Confirmar correo con el código de 6 dígitos
  Future<AppUser> confirmEmail({required String email, required String code});

  Future<void> resendConfirmation(String email);

  // ---- Recuperar contraseña con el código que llega al correo
  /// Devuelve null si la contraseña ya cambió. Si la cuenta tiene verificación
  /// en dos pasos devuelve el id del factor y falta llamar a [finishPasswordReset].
  Future<String?> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  Future<void> finishPasswordReset({
    required String factorId,
    required String code,
    required String newPassword,
  });

  // ---- Verificación en dos pasos (app de autenticación, TOTP)
  /// Completa el inicio de sesión de una cuenta con dos pasos.
  Future<AppUser> loginMfa({required String factorId, required String code});

  /// Id del factor activo, o null si la cuenta no tiene dos pasos.
  Future<String?> mfaFactorId();

  Future<MfaEnrollment> mfaEnroll();

  Future<void> mfaVerifyEnroll({required String factorId, required String code});

  Future<void> mfaDisable({required String factorId, required String code});

  Future<AppUser> updateName({required String userId, required String name});

  Future<void> deleteAccount({
    required String userId,
    required String password,
  });
}

/// Datos para configurar la app de autenticación.
class MfaEnrollment {
  const MfaEnrollment({required this.factorId, required this.secret, required this.uri});

  final String factorId;

  /// Clave para escribir a mano si no se puede escanear el QR.
  final String secret;

  /// Enlace `otpauth://` que se muestra como código QR.
  final String uri;
}
