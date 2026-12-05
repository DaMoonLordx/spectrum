import '../entities/app_user.dart';
import '../entities/user_role.dart';
import '../repositories/auth_repository.dart';

class LoginUseCase {
  const LoginUseCase(this._repository);
  final AuthRepository _repository;

  Future<AppUser> call(String email, String password) =>
      _repository.login(email: email, password: password);
}

class RegisterUseCase {
  const RegisterUseCase(this._repository);
  final AuthRepository _repository;

  Future<AppUser> call({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required DateTime birthDate,
  }) =>
      _repository.register(
        name: name,
        email: email,
        password: password,
        role: role,
        birthDate: birthDate,
      );
}

class LogoutUseCase {
  const LogoutUseCase(this._repository);
  final AuthRepository _repository;

  Future<void> call() => _repository.logout();
}

class RestoreSessionUseCase {
  const RestoreSessionUseCase(this._repository);
  final AuthRepository _repository;

  Future<AppUser?> call() => _repository.restoreSession();
}

class ChangePasswordUseCase {
  const ChangePasswordUseCase(this._repository);
  final AuthRepository _repository;

  Future<void> call({
    required String userId,
    required String currentPassword,
    required String newPassword,
    String? mfaCode,
  }) =>
      _repository.changePassword(
        userId: userId,
        currentPassword: currentPassword,
        newPassword: newPassword,
        mfaCode: mfaCode,
      );
}

class UpdateNameUseCase {
  const UpdateNameUseCase(this._repository);
  final AuthRepository _repository;

  Future<AppUser> call({required String userId, required String name}) =>
      _repository.updateName(userId: userId, name: name);
}

class DeleteAccountUseCase {
  const DeleteAccountUseCase(this._repository);
  final AuthRepository _repository;

  Future<void> call({required String userId, required String password}) =>
      _repository.deleteAccount(userId: userId, password: password);
}

class RecoverAccessUseCase {
  const RecoverAccessUseCase(this._repository);
  final AuthRepository _repository;

  Future<void> call(String email) => _repository.recoverAccess(email);
}
