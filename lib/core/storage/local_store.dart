import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Almacenamiento local clave → JSON.
///
/// - Las lecturas son síncronas (se cargan en memoria al abrir).
/// - Las escrituras actualizan la memoria al instante y luego el disco.
/// - Si el disco falla, la app sigue funcionando solo en memoria.
class LocalStore {
  LocalStore._(this._prefs, this._cache);

  static const String _prefix = 'spectrum.';

  final SharedPreferences? _prefs;
  final Map<String, String> _cache;

  static Future<LocalStore> open() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cache = <String, String>{};
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(_prefix)) continue;
        final value = prefs.get(key);
        if (value is String) cache[key] = value;
      }
      return LocalStore._(prefs, cache);
    } catch (e) {
      debugPrint('LocalStore: sin acceso a disco ($e). Se usará memoria.');
      return LocalStore._(null, <String, String>{});
    }
  }

  /// Almacenamiento solo en memoria (pruebas).
  factory LocalStore.memory() => LocalStore._(null, <String, String>{});

  Object? readJson(String key) {
    final raw = _cache['$_prefix$key'];
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? readMap(String key) {
    final value = readJson(key);
    return value is Map<String, dynamic> ? value : null;
  }

  /// Devuelve null si la clave no existe (distinto de lista vacía).
  List<Map<String, dynamic>>? readMapList(String key) {
    final value = readJson(key);
    if (value is! List) return null;
    return value.whereType<Map<String, dynamic>>().toList();
  }

  String? readString(String key) {
    final value = readJson(key);
    return value is String ? value : null;
  }

  Future<void> writeJson(String key, Object? value) async {
    final encoded = jsonEncode(value);
    _cache['$_prefix$key'] = encoded;
    try {
      await _prefs?.setString('$_prefix$key', encoded);
    } catch (e) {
      debugPrint('LocalStore: no se pudo guardar "$key" ($e)');
    }
  }

  Future<void> remove(String key) async {
    _cache.remove('$_prefix$key');
    try {
      await _prefs?.remove('$_prefix$key');
    } catch (e) {
      debugPrint('LocalStore: no se pudo borrar "$key" ($e)');
    }
  }

  Future<void> removeAll(Iterable<String> keys) async {
    for (final key in keys.toList()) {
      await remove(key);
    }
  }
}
