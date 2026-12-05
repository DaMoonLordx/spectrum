import 'package:flutter/foundation.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/failures/auth_exception.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/auth_usecases.dart';

/// Datos para configurar la app de autenticación (QR + clave manual).
class TwoFactorSetup {
  const TwoFactorSetup({required this.factorId, required this.secret, required this.uri});

  factory TwoFactorSetup.from(MfaEnrollment e) =>
      TwoFactorSetup(factorId: e.factorId, secret: e.secret, uri: e.uri);

  final String factorId;
  final String secret;

  /// Enlace `otpauth://` que se dibuja como QR.
  final String uri;

  // Nombres alternativos, por si una pantalla los usa.
  String get qrUri => uri;
  String get otpauthUri => uri;
  String get qrData => uri;
  String get manualKey => secret;
}

/// Estado de autenticación. Las pantallas lo escuchan con ListenableBuilder.
class AuthController extends ChangeNotifier {
  AuthController({
    required LoginUseCase login,
    required RegisterUseCase register,
    required LogoutUseCase logout,
    required RestoreSessionUseCase restoreSession,
    required ChangePasswordUseCase changePassword,
    required UpdateNameUseCase updateName,
    required DeleteAccountUseCase deleteAccount,
    required RecoverAccessUseCase recoverAccess,
    required AuthRepository repository,
  })  : _repository = repository,
        _login = login,
        _register = register,
        _logout = logout,
        _restoreSession = restoreSession,
        _changePassword = changePassword,
        _updateName = updateName,
        _deleteAccount = deleteAccount,
        _recoverAccess = recoverAccess;

  final AuthRepository _repository;
  final LoginUseCase _login;
  final RegisterUseCase _register;
  final LogoutUseCase _logout;
  final RestoreSessionUseCase _restoreSession;
  final ChangePasswordUseCase _changePassword;
  final UpdateNameUseCase _updateName;
  final DeleteAccountUseCase _deleteAccount;
  final RecoverAccessUseCase _recoverAccess;

  // Límite de intentos de acceso (además del límite propio del servidor).
  static const int _maxAttempts = 5;
  static const Duration _lockFor = Duration(minutes: 1);
  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  /// Se espera justo después de iniciar sesión o recuperar la sesión, antes de
  /// decidir a qué pantalla ir (ej. descargar el perfil musical del servidor).
  Future<void> Function(AppUser user)? onSignedIn;

  AppUser? _user;
  bool _isLoading = false;
  String? _error;

  // Pasos que faltan para terminar de entrar (los muestra la pantalla de acceso).
  String? _pendingMfaFactorId;
  String? _pendingConfirmEmail;

  /// Si no es null, la cuenta tiene dos pasos y falta el código de la app.
  String? get pendingMfaFactorId => _pendingMfaFactorId;

  /// Si no es null, falta confirmar este correo con el código de 6 dígitos.
  String? get pendingConfirmEmail => _pendingConfirmEmail;

  AppUser? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Recupera la sesión guardada al abrir la app.
  Future<void> restore() async {
    try {
      _user = await _restoreSession();
      await _afterSignIn();
    } catch (_) {
      _user = null;
    }
    notifyListeners();
  }

  Future<bool> signIn(String email, String password) async {
    final lock = _lockedUntil;
    if (lock != null && DateTime.now().isBefore(lock)) {
      final secs = lock.difference(DateTime.now()).inSeconds + 1;
      _error = 'Demasiados intentos. Espera $secs s e inténtalo de nuevo.';
      notifyListeners();
      return false;
    }
    final ok = await _run(() => _login(email, password));
    if (ok) {
      _failedAttempts = 0;
      _lockedUntil = null;
    } else if (_pendingMfaFactorId != null || _pendingConfirmEmail != null) {
      // Falta un paso (código de dos pasos o confirmar el correo): no es un error.
    } else if (++_failedAttempts >= _maxAttempts) {
      _failedAttempts = 0;
      _lockedUntil = DateTime.now().add(_lockFor);
      _error = 'Demasiados intentos. Espera 1 minuto e inténtalo de nuevo.';
      notifyListeners();
    }
    return ok;
  }

  Future<bool> recoverAccess(String email) =>
      _runVoid(() => _recoverAccess(email));

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required DateTime birthDate,
  }) =>
      _run(() => _register(
            name: name,
            email: email,
            password: password,
            role: role,
            birthDate: birthDate,
          ));

  Future<void> signOut() async {
    await _logout();
    _user = null;
    _error = null;
    notifyListeners();
  }

  Future<bool> updateName(String name) {
    final current = _user;
    if (current == null) return Future.value(false);
    return _run(() => _updateName(userId: current.id, name: name));
  }

  Future<bool> changePassword(String current, String next, {String? mfaCode}) {
    final user = _user;
    if (user == null) return Future.value(false);
    return _runVoid(() => _changePassword(
          userId: user.id,
          currentPassword: current,
          newPassword: next,
          mfaCode: mfaCode,
        ));
  }

  /// Confirma el correo con el código de 6 dígitos y entra.
  Future<bool> confirmEmail(String email, String code) =>
      _run(() => _repository.confirmEmail(email: email, code: code));

  Future<bool> resendConfirmation(String email) =>
      _runVoid(() => _repository.resendConfirmation(email));

  /// Completa el inicio de sesión con el código de la app de autenticación.
  Future<bool> loginMfa(String code) async {
    final factorId = _pendingMfaFactorId;
    if (factorId == null) return false;
    final ok = await _run(() => _repository.loginMfa(factorId: factorId, code: code));
    if (!ok && _error != null) _pendingMfaFactorId = factorId; // se puede reintentar
    notifyListeners();
    return ok;
  }

  /// Cancela el segundo paso: se cierra la sesión que había quedado a medias.
  Future<void> cancelMfa() async {
    _pendingMfaFactorId = null;
    try {
      await _logout();
    } catch (_) {}
    _user = null;
    notifyListeners();
  }

  // ---------------------------------------------------- dos pasos (hojas/diálogos)

  String? _twoFactorFactorId;
  TwoFactorSetup? _pendingSetup;

  /// Id del factor activo (null = dos pasos desactivados). Ver [refreshTwoFactor].
  String? get twoFactorFactorId => _twoFactorFactorId;
  bool get twoFactorEnabled => _twoFactorFactorId != null;
  TwoFactorSetup? get pendingSetup => _pendingSetup;

  /// Consulta si la cuenta tiene dos pasos activos.
  Future<bool> refreshTwoFactor() async {
    try {
      _twoFactorFactorId = await _repository.mfaFactorId();
    } catch (_) {
      _twoFactorFactorId = null;
    }
    notifyListeners();
    return twoFactorEnabled;
  }

  /// Verifica el código de la app (inicio de sesión con dos pasos).
  Future<bool> verifyTwoFactor(String code) => loginMfa(code);

  /// Cancela la verificación pendiente y cierra la sesión a medias.
  Future<void> cancelTwoFactor() => cancelMfa();

  /// Paso 1 de activar: genera QR y clave. Devuelve null si falló ([error]).
  Future<TwoFactorSetup?> startTwoFactorSetup() async {
    TwoFactorSetup? result;
    final ok = await _runVoid(() async {
      result = TwoFactorSetup.from(await _repository.mfaEnroll());
    });
    _pendingSetup = ok ? result : null;
    notifyListeners();
    return _pendingSetup;
  }

  /// Paso 2 de activar: confirma con el código de 6 dígitos.
  Future<bool> confirmTwoFactorSetup(String code, {String? factorId}) async {
    final id = factorId ?? _pendingSetup?.factorId;
    if (id == null) return false;
    final ok = await _runVoid(
        () => _repository.mfaVerifyEnroll(factorId: id, code: code));
    if (ok) {
      _twoFactorFactorId = id;
      _pendingSetup = null;
      notifyListeners();
    }
    return ok;
  }

  /// Descarta una activación a medias.
  void cancelTwoFactorSetup() {
    _pendingSetup = null;
    notifyListeners();
  }

  /// Desactiva los dos pasos (pide un código vigente).
  Future<bool> disableTwoFactor(String code, {String? factorId}) async {
    final id = factorId ?? _twoFactorFactorId ?? await _repository.mfaFactorId();
    if (id == null) return true;
    final ok = await _runVoid(
        () => _repository.mfaDisable(factorId: id, code: code));
    if (ok) {
      _twoFactorFactorId = null;
      notifyListeners();
    }
    return ok;
  }

  Future<bool> deleteAccount(String password) {
    final user = _user;
    if (user == null) return Future.value(false);
    return _runVoid(
      () => _deleteAccount(userId: user.id, password: password),
      clearUser: true,
    );
  }

  Future<void> _afterSignIn() async {
    final user = _user;
    final hook = onSignedIn;
    if (user == null || hook == null) return;
    try {
      await hook(user);
    } catch (_) {
      // Un fallo al precargar datos no debe impedir entrar.
    }
  }

  Future<bool> _run(Future<AppUser> Function() action) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    _pendingMfaFactorId = null;
    _pendingConfirmEmail = null;
    try {
      _user = await action();
      await _afterSignIn();
      return true;
    } on MfaRequired catch (e) {
      _pendingMfaFactorId = e.factorId;
      return false;
    } on EmailConfirmationRequired catch (e) {
      _pendingConfirmEmail = e.email;
      return false;
    } on AuthException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Ocurrió un error inesperado. Inténtalo de nuevo.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _runVoid(
    Future<void> Function() action, {
    bool clearUser = false,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      if (clearUser) _user = null;
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Ocurrió un error inesperado. Inténtalo de nuevo.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
