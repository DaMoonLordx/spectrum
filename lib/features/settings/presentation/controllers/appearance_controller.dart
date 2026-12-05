import 'package:flutter/foundation.dart';

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../domain/settings_models.dart';

/// Apariencia de la app. Es por dispositivo: se aplica incluso antes de iniciar
/// sesión y se conserva al cerrar la app.
class AppearanceController extends ChangeNotifier {
  AppearanceController(this._store) {
    final json = _store.readMap(StoreKeys.appearance);
    if (json != null) _settings = AppearanceSettings.fromJson(json);
  }

  final LocalStore _store;
  AppearanceSettings _settings = const AppearanceSettings();

  AppearanceSettings get settings => _settings;
  AppThemeMode get themeMode => _settings.themeMode;
  int get accentIndex => _settings.accentIndex;
  double get textScale => _settings.textScale;
  bool get reduceMotion => _settings.reduceMotion;
  bool get highContrast => _settings.highContrast;

  void _apply(AppearanceSettings next, {bool persist = true}) {
    _settings = next;
    notifyListeners();
    if (persist) _store.writeJson(StoreKeys.appearance, next.toJson());
  }

  void setThemeMode(AppThemeMode mode) =>
      _apply(_settings.copyWith(themeMode: mode));

  void setAccent(int index) => _apply(_settings.copyWith(accentIndex: index));

  /// `persist: false` mientras se arrastra el slider; se guarda al soltar.
  void setTextScale(double value, {bool persist = true}) => _apply(
        _settings.copyWith(
          textScale: value
              .clamp(AppearanceSettings.minScale, AppearanceSettings.maxScale)
              .toDouble(),
        ),
        persist: persist,
      );

  void setReduceMotion(bool value) =>
      _apply(_settings.copyWith(reduceMotion: value));

  void setHighContrast(bool value) =>
      _apply(_settings.copyWith(highContrast: value));
}
