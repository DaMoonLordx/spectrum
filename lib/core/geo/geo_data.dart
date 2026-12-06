// Permite convertir datos JSON a objetos de Dart.
import 'dart:convert';

// Proporciona acceso a los archivos incluidos en los assets de Flutter.
import 'package:flutter/services.dart' show rootBundle;

/// Representa un país.
class GeoCountry {
  const GeoCountry(this.code, this.name);

  /// Código del país (ej. MX, US, ES).
  final String code;

  /// Nombre del país en español.
  final String name;
}

/// Representa una región, estado o provincia.
class GeoRegion {
  const GeoRegion(this.name, this.cities);

  /// Nombre de la región.
  final String name;

  /// Lista de ciudades pertenecientes a la región.
  final List<String> cities;
}

/// Gestiona la carga de países, regiones y ciudades
/// almacenados en los archivos JSON de assets/geo.
///
/// Los países se almacenan en `countries.json`.
/// Cada país tiene su propio archivo JSON con sus regiones
/// y ciudades.
///
/// Implementa caché para evitar cargar los mismos archivos
/// múltiples veces.
class GeoData {
  // Constructor privado para impedir instancias.
  GeoData._();

  /// Caché de países cargados.
  static List<GeoCountry>? _countries;

  /// Caché de regiones cargadas por código de país.
  static final Map<String, List<GeoRegion>> _regions = {};

  /// Obtiene la lista de países.
  ///
  /// Si ya fueron cargados anteriormente, devuelve los datos
  /// almacenados en caché.
  static Future<List<GeoCountry>> countries() async {
    final cached = _countries;

    // Devuelve los datos almacenados si ya existen.
    if (cached != null) return cached;

    // Carga y decodifica el archivo JSON de países.
    final raw = jsonDecode(
      await rootBundle.loadString('assets/geo/countries.json'),
    );

    // Convierte cada elemento JSON en un objeto GeoCountry.
    return _countries = [
      for (final c in raw as List)
        GeoCountry('${c['c']}', '${c['n']}'),
    ];
  }

  /// Obtiene las regiones y ciudades de un país específico.
  ///
  /// [countryCode] es el código ISO del país (ej. "MX", "US").
  ///
  /// Si la información ya fue cargada anteriormente,
  /// se devuelve desde la caché.
  static Future<List<GeoRegion>> regions(String countryCode) async {
    final cached = _regions[countryCode];

    // Devuelve la versión en caché si existe.
    if (cached != null) return cached;

    // Carga el archivo JSON correspondiente al país.
    final raw = jsonDecode(
      await rootBundle.loadString('assets/geo/$countryCode.json'),
    );

    // Convierte los datos JSON en objetos GeoRegion.
    return _regions[countryCode] = [
      for (final r in raw as List)
        GeoRegion(
          '${r[0]}', // Nombre de la región.
          [
            for (final c in r[1] as List)
              '$c' // Lista de ciudades.
          ],
        ),
    ];
  }
}
