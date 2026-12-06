// Permite convertir objetos Dart a JSON y viceversa.
import 'dart:convert';

// Proporciona herramientas de depuración y utilidades básicas de Flutter.
import 'package:flutter/foundation.dart';

// Permite almacenar datos persistentes localmente en el dispositivo.
import 'package:shared_preferences/shared_preferences.dart';

/// Sistema de almacenamiento local basado en clave → JSON.
///
/// Características:
/// - Carga todos los datos al iniciar y los mantiene en memoria.
/// - Las lecturas son rápidas porque se realizan desde la caché.
/// - Las escrituras actualizan primero la memoria y después el disco.
/// - Si el almacenamiento físico falla, la aplicación sigue funcionando
///   utilizando únicamente la memoria.
class LocalStore {
  // Constructor privado.
  LocalStore._(this._prefs, this._cache);

  /// Prefijo utilizado para identificar todas las claves
  /// pertenecientes a la aplicación.
  static const String _prefix = 'spectrum.';

  /// Instancia de SharedPreferences.
  ///
  /// Puede ser null si no existe acceso al almacenamiento local.
  final SharedPreferences? _prefs;

  /// Caché en memoria donde se almacenan todos los datos cargados.
  final Map<String, String> _cache;

  /// Abre el almacenamiento local y carga todos los datos existentes.
  static Future<LocalStore> open() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final cache = <String, String>{};

      // Carga en memoria únicamente las claves de esta aplicación.
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(_prefix)) continue;

        final value = prefs.get(key);

        if (value is String) {
          cache[key] = value;
        }
      }

      return LocalStore._(prefs, cache);
    } catch (e) {
      debugPrint(
        'LocalStore: sin acceso a disco ($e). Se usará memoria.',
      );

      // Si falla el acceso al almacenamiento,
      // continúa funcionando únicamente en memoria.
      return LocalStore._(
        null,
        <String, String>{},
      );
    }
  }

  /// Crea una instancia únicamente en memoria.
  ///
  /// Útil para pruebas unitarias o entornos temporales.
  factory LocalStore.memory() =>
      LocalStore._(
        null,
        <String, String>{},
      );

  /// Lee un valor JSON almacenado.
  ///
  /// Devuelve:
  /// - El objeto decodificado si existe.
  /// - null si no existe o es inválido.
  Object? readJson(String key) {
    final raw = _cache['$_prefix$key'];

    if (raw == null) return null;

    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  /// Lee un objeto JSON en formato Map.
  ///
  /// Devuelve null si el valor no es un mapa válido.
  Map<String, dynamic>? readMap(String key) {
    final value = readJson(key);

    return value is Map<String, dynamic>
        ? value
        : null;
  }

  /// Lee una lista de mapas JSON.
  ///
  /// Devuelve null si la clave no existe.
  /// Esto permite distinguir entre:
  /// - null → no existe información.
  /// - [] → existe una lista vacía.
  List<Map<String, dynamic>>? readMapList(String key) {
    final value = readJson(key);

    if (value is! List) return null;

    return value
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  /// Lee una cadena de texto almacenada.
  ///
  /// Devuelve null si el valor no es una cadena.
  String? readString(String key) {
    final value = readJson(key);

    return value is String
        ? value
        : null;
  }

  /// Guarda cualquier objeto en formato JSON.
  ///
  /// Primero se almacena en memoria y luego se intenta
  /// persistir en disco.
  Future<void> writeJson(
    String key,
    Object? value,
  ) async {
    final encoded = jsonEncode(value);

    // Actualiza inmediatamente la caché.
    _cache['$_prefix$key'] = encoded;

    try {
      await _prefs?.setString(
        '$_prefix$key',
        encoded,
      );
    } catch (e) {
      debugPrint(
        'LocalStore: no se pudo guardar "$key" ($e)',
      );
    }
  }

  /// Elimina una clave específica.
  ///
  /// La eliminación ocurre tanto en memoria
  /// como en almacenamiento persistente.
  Future<void> remove(String key) async {
    _cache.remove('$_prefix$key');

    try {
      await _prefs?.remove('$_prefix$key');
    } catch (e) {
      debugPrint(
        'LocalStore: no se pudo borrar "$key" ($e)',
      );
    }
  }

  /// Elimina múltiples claves.
  ///
  /// Ejecuta la eliminación una por una.
  Future<void> removeAll(
    Iterable<String> keys,
  ) async {
    for (final key in keys.toList()) {
      await remove(key);
    }
  }
}
