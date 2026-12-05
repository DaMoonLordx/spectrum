import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/utils/formatters.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/failures/auth_exception.dart';
import '../../domain/repositories/auth_repository.dart';

/// Autenticación real con Supabase Auth.
///
/// - Las contraseñas las guarda Supabase con hash seguro (bcrypt); la app
///   nunca las almacena.
/// - El rol y el estado (activo/suspendido) viven en la tabla `profiles` y
///   solo un administrador puede cambiarlos (ver supabase/schema.sql).
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final sb.SupabaseClient _client;

  static UserRole _roleFrom(Object? value) => switch (value) {
        'administrador' => UserRole.admin,
        'operador' => UserRole.operador,
        _ => UserRole.cliente,
      };

  /// Convierte los errores del servidor en mensajes claros en español.
  /// (El mensaje original queda en la consola para poder revisarlo.)
  static String _translate(sb.AuthException e) {
    debugPrint('Auth: ${e.message} (${e.statusCode})');
    final msg = e.message.toLowerCase();
    if (msg.contains('invalid login') || msg.contains('invalid credentials')) {
      return 'Correo o contraseña incorrectos';
    }
    if (msg.contains('not confirmed')) {
      return 'Confirma tu correo antes de iniciar sesión';
    }
    if (msg.contains('already registered') || msg.contains('already exists')) {
      return 'Ya existe una cuenta con ese correo';
    }
    if (msg.contains('rate limit') || e.statusCode == '429') {
      return 'Demasiados intentos. Espera unos minutos';
    }
    if (msg.contains('database error')) {
      return 'No se pudo crear la cuenta. Verifica que seas mayor de 18 años y que aceptaste los términos';
    }
    if (msg.contains('totp') || msg.contains('mfa') || msg.contains('aal2')) {
      return 'El código de verificación es incorrecto. Revisa tu app de autenticación';
    }
    if (msg.contains('session') || msg.contains('jwt')) {
      return 'Tu sesión expiró. Vuelve a iniciar sesión';
    }
    if (msg.contains('expired') || msg.contains('otp') || msg.contains('token')) {
      return 'El código es incorrecto o ya venció. Pide uno nuevo';
    }
    if (msg.contains('different from the old') || msg.contains('same password')) {
      return 'La nueva contraseña debe ser distinta a la actual';
    }
    if (msg.contains('reauthentication')) {
      return 'Por seguridad, cierra sesión, vuelve a entrar e inténtalo de nuevo';
    }
    if (msg.contains('session') || msg.contains('jwt')) {
      return 'Tu sesión expiró. Vuelve a iniciar sesión';
    }
    if (msg.contains('weak') || msg.contains('password')) {
      return 'La contraseña es muy débil. Usa mínimo 8 caracteres con letras y números';
    }
    return 'No se pudo completar la operación. Inténtalo de nuevo';
  }

  // ---------------------------------------------------- dos pasos (TOTP)

  /// ¿La sesión actual todavía necesita el código de dos pasos?
  Future<bool> _needsMfa() async {
    final aal = _client.auth.mfa.getAuthenticatorAssuranceLevel();
    return aal.nextLevel == sb.AuthenticatorAssuranceLevels.aal2 &&
        aal.currentLevel != sb.AuthenticatorAssuranceLevels.aal2;
  }

  Future<String?> _verifiedFactorId() async {
    final res = await _client.auth.mfa.listFactors();
    return res.totp.isEmpty ? null : res.totp.first.id;
  }

  /// Lee el perfil y bloquea el acceso a cuentas inactivas o suspendidas.
  Future<AppUser> _loadUser(String id) async {
    final row =
        await _client.from('profiles').select().eq('id', id).maybeSingle();
    if (row == null) {
      await _client.auth.signOut();
      throw const AuthException('No se encontró tu perfil');
    }
    if (row['is_active'] != true) {
      await _client.auth.signOut();
      throw const AuthException(
          'Tu cuenta está inactiva. Contacta a un administrador.');
    }
    final until = DateTime.tryParse('${row['suspended_until'] ?? ''}');
    if (until != null && until.isAfter(DateTime.now())) {
      await _client.auth.signOut();
      throw AuthException(
          'Tu cuenta está suspendida hasta el ${Formatters.date(until.toLocal())}.');
    }
    return AppUser(
      id: id,
      name: '${row['name']}',
      email: '${row['email']}',
      role: _roleFrom(row['role']),
      birthDate: DateTime.tryParse('${row['birth_date']}'),
    );
  }

  @override
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = res.user;
      if (user == null) {
        throw const AuthException('Correo o contraseña incorrectos');
      }
      // Cuenta con dos pasos: falta el código de la app de autenticación.
      if (await _needsMfa()) {
        final factorId = await _verifiedFactorId();
        if (factorId != null) throw MfaRequired(factorId);
      }
      return await _loadUser(user.id);
    } on sb.AuthException catch (e) {
      if (e.message.toLowerCase().contains('not confirmed')) {
        throw EmailConfirmationRequired(email.trim().toLowerCase());
      }
      throw AuthException(_translate(e));
    } on sb.PostgrestException {
      throw const AuthException('No se pudo cargar tu perfil. Inténtalo de nuevo');
    }
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required UserRole role, // se ignora: el servidor siempre crea "cliente"
    required DateTime birthDate,
  }) async {
    try {
      final res = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'name': name.trim(),
          'birth_date': birthDate.toIso8601String().substring(0, 10),
          'accepted_terms': true,
        },
      );
      final user = res.user;
      if (user == null) {
        throw const AuthException('No se pudo crear la cuenta');
      }
      if (res.session == null) {
        // Se pide el código de 6 dígitos que llegó al correo.
        throw EmailConfirmationRequired(email.trim().toLowerCase());
      }
      return await _loadUser(user.id);
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    } on sb.PostgrestException {
      throw const AuthException('No se pudo crear tu perfil. Inténtalo de nuevo');
    }
  }

  @override
  Future<void> logout() => _client.auth.signOut();

  @override
  Future<void> recoverAccess(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim().toLowerCase());
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  @override
  Future<AppUser?> restoreSession() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    try {
      // Una sesión a medias (faltó el código de dos pasos) no entra sola.
      if (await _needsMfa()) {
        await _client.auth.signOut();
        return null;
      }
      return await _loadUser(session.user.id);
    } catch (_) {
      return null;
    }
  }

  /// Verifica la contraseña actual iniciando sesión de nuevo.
  Future<void> _verifyPassword(String password) async {
    final email = _client.auth.currentUser?.email;
    if (email == null) throw const AuthException('Tu sesión expiró');
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } on sb.AuthException {
      throw const AuthException('La contraseña actual no es correcta');
    }
  }

  @override
  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    String? mfaCode,
  }) async {
    if (currentPassword == newPassword) {
      throw const AuthException('La nueva contraseña debe ser distinta');
    }
    try {
      // Si la cuenta tiene dos pasos, se pide el código ANTES de tocar la sesión.
      final factorId = await _verifiedFactorId();
      final code = mfaCode?.trim() ?? '';
      if (factorId != null && code.isEmpty) {
        throw const AuthException('Escribe el código de tu app de verificación');
      }
      await _verifyPassword(currentPassword);
      if (factorId != null) {
        await _client.auth.mfa.challengeAndVerify(factorId: factorId, code: code);
      }
      await _client.auth.updateUser(sb.UserAttributes(password: newPassword));
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  // ------------------------------------------------ confirmar correo (código)

  @override
  Future<AppUser> confirmEmail({required String email, required String code}) async {
    try {
      final res = await _client.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: code.trim(),
        type: sb.OtpType.signup,
      );
      final user = res.user ?? _client.auth.currentUser;
      if (user == null) throw const AuthException('No se pudo confirmar el correo');
      return await _loadUser(user.id);
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    } on sb.PostgrestException {
      throw const AuthException('No se pudo cargar tu perfil. Inténtalo de nuevo');
    }
  }

  @override
  Future<void> resendConfirmation(String email) async {
    try {
      await _client.auth
          .resend(type: sb.OtpType.signup, email: email.trim().toLowerCase());
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  // ------------------------------------- recuperar contraseña (con código)

  @override
  Future<String?> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _client.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: code.trim(),
        type: sb.OtpType.recovery,
      );
      // Con dos pasos, Supabase pide también el código de la app para cambiarla.
      if (await _needsMfa()) {
        final factorId = await _verifiedFactorId();
        if (factorId != null) return factorId;
      }
      await _client.auth.updateUser(sb.UserAttributes(password: newPassword));
      await _client.auth.signOut();
      return null;
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  @override
  Future<void> finishPasswordReset({
    required String factorId,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _client.auth.mfa.challengeAndVerify(factorId: factorId, code: code.trim());
      await _client.auth.updateUser(sb.UserAttributes(password: newPassword));
      await _client.auth.signOut();
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  // ----------------------------------------- verificación en dos pasos (TOTP)

  @override
  Future<AppUser> loginMfa({required String factorId, required String code}) async {
    try {
      await _client.auth.mfa.challengeAndVerify(factorId: factorId, code: code.trim());
      final id = _client.auth.currentUser?.id;
      if (id == null) throw const AuthException('Tu sesión expiró. Vuelve a iniciar sesión');
      return await _loadUser(id);
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    } on sb.PostgrestException {
      throw const AuthException('No se pudo cargar tu perfil. Inténtalo de nuevo');
    }
  }

  @override
  Future<String?> mfaFactorId() async {
    try {
      return await _verifiedFactorId();
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  @override
  Future<MfaEnrollment> mfaEnroll() async {
    try {
      // Se limpian intentos anteriores que nunca se confirmaron.
      final factors = await _client.auth.mfa.listFactors();
      for (final f in factors.all) {
        if (f.status == sb.FactorStatus.unverified) {
          try {
            await _client.auth.mfa.unenroll(f.id);
          } catch (_) {}
        }
      }
      final res = await _client.auth.mfa.enroll(
        issuer: 'Spectrum',
        friendlyName: 'Spectrum ${DateTime.now().millisecondsSinceEpoch}',
      );
      final totp = res.totp;
      if (totp == null) {
        throw const AuthException('No se pudo preparar la verificación en dos pasos');
      }
      return MfaEnrollment(factorId: res.id, secret: totp.secret, uri: totp.uri);
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  @override
  Future<void> mfaVerifyEnroll({required String factorId, required String code}) async {
    try {
      await _client.auth.mfa.challengeAndVerify(factorId: factorId, code: code.trim());
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  @override
  Future<void> mfaDisable({required String factorId, required String code}) async {
    try {
      // Quitar los dos pasos exige haber verificado el código en esta sesión.
      await _client.auth.mfa.challengeAndVerify(factorId: factorId, code: code.trim());
      await _client.auth.mfa.unenroll(factorId);
    } on sb.AuthException catch (e) {
      throw AuthException(_translate(e));
    }
  }

  @override
  Future<AppUser> updateName({
    required String userId,
    required String name,
  }) async {
    try {
      await _client
          .from('profiles')
          .update({'name': name.trim()}).eq('id', userId);
      return await _loadUser(userId);
    } on sb.PostgrestException {
      throw const AuthException('No se pudo guardar tu nombre');
    }
  }

  @override
  Future<void> deleteAccount({
    required String userId,
    required String password,
  }) async {
    await _verifyPassword(password);
    try {
      await _client.rpc('delete_my_account');
    } on sb.PostgrestException {
      throw const AuthException('No se pudo eliminar la cuenta');
    }
    try {
      await _client.auth.signOut();
    } catch (_) {}
  }
}
