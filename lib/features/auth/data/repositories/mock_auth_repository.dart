import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/failures/auth_exception.dart';
import '../../domain/repositories/auth_repository.dart';

class _Account {
  const _Account(this.user, this.hash);

  final AppUser user;
  final String hash;

  _Account copyWith({AppUser? user, String? hash}) =>
      _Account(user ?? this.user, hash ?? this.hash);

  Map<String, dynamic> toJson() => {...user.toJson(), 'hash': hash};

  static _Account? tryFromJson(Map<String, dynamic> json) {
    final hash = json['hash'];
    if (hash is! String || json['id'] == null || json['email'] == null) {
      return null;
    }
    return _Account(AppUser.fromJson(json), hash);
  }
}

/// Repositorio falso con persistencia local. Simula latencia de red.
///
/// Las cuentas y la sesión se guardan en [LocalStore], así que sobreviven
/// al cierre de la app. Las contraseñas NO se guardan en texto plano (solo un
/// hash), pero esto sigue siendo un mock: con un backend real el hash y la
/// sesión (token) los maneja el servidor.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._store) {
    _accounts = _loadAccounts();
    unawaited(_persist());
  }

  final LocalStore _store;
  late List<_Account> _accounts;

  /// Cuentas de demostración: no se pueden eliminar.
  static const Set<String> demoIds = {'1', '2', '3'};

  static String _hash(String email, String password) {
    final bytes =
        utf8.encode('spectrum::${email.trim().toLowerCase()}::$password');
    return sha256.convert(bytes).toString();
  }

  List<_Account> _loadAccounts() {
    final stored = _store.readMapList(StoreKeys.authAccounts);
    if (stored != null) {
      final parsed =
          stored.map(_Account.tryFromJson).whereType<_Account>().toList();
      if (parsed.isNotEmpty) return parsed;
    }
    return [
      _Account(
        const AppUser(
          id: '1',
          name: 'Admin Spectrum',
          email: 'admin@spectrum.com',
          role: UserRole.admin,
        ),
        _hash('admin@spectrum.com', 'Admin1234'),
      ),
      _Account(
        AppUser(
          id: '2',
          name: 'Valeria Montes',
          email: 'cliente@spectrum.com',
          role: UserRole.cliente,
          birthDate: DateTime(2005, 5, 14),
        ),
        _hash('cliente@spectrum.com', 'Cliente1234'),
      ),
      _Account(
        const AppUser(
          id: '3',
          name: 'Omar Operador',
          email: 'operador@spectrum.com',
          role: UserRole.operador,
        ),
        _hash('operador@spectrum.com', 'Operador1234'),
      ),
    ];
  }

  Future<void> _persist() => _store.writeJson(
        StoreKeys.authAccounts,
        _accounts.map((a) => a.toJson()).toList(),
      );

  /// Estado que el administrador gestiona desde su dashboard.
  Set<String> _adminSet(String field) {
    final state = _store.readMap(StoreKeys.adminUsersState);
    final list = state?[field];
    if (list is! List) return <String>{};
    return list.map((e) => '$e').toSet();
  }

  AuthException? _blockedReason(_Account account) {
    if (_adminSet('deleted').contains(account.user.id)) {
      return const AuthException(
          'Esta cuenta fue eliminada por un administrador');
    }
    if (_adminSet('disabled').contains(account.user.id)) {
      return const AuthException(
          'Tu cuenta está desactivada. Contacta a un administrador');
    }
    return null;
  }

  _Account? _byId(String id) {
    for (final a in _accounts) {
      if (a.user.id == id) return a;
    }
    return null;
  }

  Future<void> _setSession(String? id) => id == null
      ? _store.remove(StoreKeys.authSession)
      : _store.writeJson(StoreKeys.authSession, id);

  @override
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final normalized = email.trim().toLowerCase();
    for (final account in _accounts) {
      if (account.user.email == normalized &&
          account.hash == _hash(normalized, password)) {
        final blocked = _blockedReason(account);
        if (blocked != null) throw blocked;
        await _setSession(account.user.id);
        return account.user;
      }
    }
    throw const AuthException('Correo o contraseña incorrectos');
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required DateTime birthDate,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final normalized = email.trim().toLowerCase();
    final exists = _accounts.any((a) => a.user.email == normalized);
    if (exists) {
      throw const AuthException('Ya existe una cuenta con ese correo');
    }
    final user = AppUser(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      email: normalized,
      role: role,
      birthDate: birthDate,
    );
    _accounts = [..._accounts, _Account(user, _hash(normalized, password))];
    await _persist();
    await _setSession(user.id);
    return user;
  }

  @override
  Future<void> logout() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await _setSession(null);
  }

  @override
  Future<void> recoverAccess(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<AppUser?> restoreSession() async {
    final id = _store.readString(StoreKeys.authSession);
    if (id == null) return null;
    final account = _byId(id);
    if (account == null || _blockedReason(account) != null) {
      await _setSession(null);
      return null;
    }
    return account.user;
  }

  @override
  Future<void> changePassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    String? mfaCode,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final account = _byId(userId);
    if (account == null) throw const AuthException('No se encontró tu cuenta');
    if (account.hash != _hash(account.user.email, currentPassword)) {
      throw const AuthException('La contraseña actual no es correcta');
    }
    if (currentPassword == newPassword) {
      throw const AuthException('La nueva contraseña debe ser distinta');
    }
    _accounts = [
      for (final a in _accounts)
        if (a.user.id == userId)
          a.copyWith(hash: _hash(a.user.email, newPassword))
        else
          a,
    ];
    await _persist();
  }

  @override
  Future<AppUser> updateName({
    required String userId,
    required String name,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final account = _byId(userId);
    if (account == null) throw const AuthException('No se encontró tu cuenta');
    final updated = account.user.copyWith(name: name.trim());
    _accounts = [
      for (final a in _accounts)
        if (a.user.id == userId) a.copyWith(user: updated) else a,
    ];
    await _persist();
    return updated;
  }

  @override
  Future<void> deleteAccount({
    required String userId,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (demoIds.contains(userId)) {
      throw const AuthException(
          'Las cuentas de demostración no se pueden eliminar');
    }
    final account = _byId(userId);
    if (account == null) throw const AuthException('No se encontró tu cuenta');
    if (account.hash != _hash(account.user.email, password)) {
      throw const AuthException('La contraseña no es correcta');
    }
    _accounts = _accounts.where((a) => a.user.id != userId).toList();
    await _persist();
    await _setSession(null);
  }

  // ---- Solo con Supabase (en modo demostración no hay correo ni dos pasos).
  static const _needsSupabase =
      AuthException('Esta función necesita conexión con Supabase');

  @override
  Future<AppUser> confirmEmail({required String email, required String code}) =>
      throw _needsSupabase;

  @override
  Future<void> resendConfirmation(String email) => throw _needsSupabase;

  @override
  Future<String?> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) =>
      throw _needsSupabase;

  @override
  Future<void> finishPasswordReset({
    required String factorId,
    required String code,
    required String newPassword,
  }) =>
      throw _needsSupabase;

  @override
  Future<AppUser> loginMfa({required String factorId, required String code}) =>
      throw _needsSupabase;

  @override
  Future<String?> mfaFactorId() async => null;

  @override
  Future<MfaEnrollment> mfaEnroll() => throw _needsSupabase;

  @override
  Future<void> mfaVerifyEnroll({required String factorId, required String code}) =>
      throw _needsSupabase;

  @override
  Future<void> mfaDisable({required String factorId, required String code}) =>
      throw _needsSupabase;
}
