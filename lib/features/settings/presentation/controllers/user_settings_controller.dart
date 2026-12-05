import 'package:flutter/foundation.dart';

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../domain/settings_models.dart';

/// Ajustes de la cuenta activa (notificaciones, privacidad, cuenta).
/// Se cargan al iniciar sesión y se guardan en cada cambio.
class UserSettingsController extends ChangeNotifier {
  UserSettingsController(this._store);

  final LocalStore _store;
  String? _userId;
  UserSettings _settings = const UserSettings();

  UserSettings get settings => _settings;
  NotificationSettings get notifications => _settings.notifications;
  PrivacySettings get privacy => _settings.privacy;
  AccountSettings get account => _settings.account;

  void bind(String? userId) {
    _userId = userId;
    if (userId == null) {
      _settings = const UserSettings();
    } else {
      final json = _store.readMap(StoreKeys.settings(userId));
      _settings =
          json == null ? const UserSettings() : UserSettings.fromJson(json);
    }
    notifyListeners();
  }

  void _apply(UserSettings next) {
    _settings = next;
    notifyListeners();
    final id = _userId;
    if (id != null) {
      _store.writeJson(StoreKeys.settings(id), next.toJson());
    }
  }

  void updateNotifications(NotificationSettings value) =>
      _apply(_settings.copyWith(notifications: value));

  void updatePrivacy(PrivacySettings value) =>
      _apply(_settings.copyWith(privacy: value));

  void updateAccount(AccountSettings value) =>
      _apply(_settings.copyWith(account: value));

  void unblock(String name) => updatePrivacy(
        privacy.copyWith(
            blocked: privacy.blocked.where((b) => b != name).toList()),
      );

  void markPasswordUpdated() =>
      updateAccount(account.copyWith(passwordUpdatedAt: DateTime.now()));
}
