import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class GeoCountry {
  const GeoCountry(this.code, this.name);
  final String code;
  final String name;
}

class GeoRegion {
  const GeoRegion(this.name, this.cities);
  final String name;
  final List<String> cities;
}

/// Todos los países, regiones/estados y ciudades del mundo (assets/geo).
/// Los países vienen en español; las regiones y ciudades con su nombre local.
/// Cada país se carga solo cuando se necesita.
class GeoData {
  GeoData._();

  static List<GeoCountry>? _countries;
  static final Map<String, List<GeoRegion>> _regions = {};

  static Future<List<GeoCountry>> countries() async {
    final cached = _countries;
    if (cached != null) return cached;
    final raw = jsonDecode(await rootBundle.loadString('assets/geo/countries.json'));
    return _countries = [
      for (final c in raw as List) GeoCountry('${c['c']}', '${c['n']}'),
    ];
  }

  static Future<List<GeoRegion>> regions(String countryCode) async {
    final cached = _regions[countryCode];
    if (cached != null) return cached;
    final raw = jsonDecode(await rootBundle.loadString('assets/geo/$countryCode.json'));
    return _regions[countryCode] = [
      for (final r in raw as List)
        GeoRegion('${r[0]}', [for (final c in r[1] as List) '$c']),
    ];
  }
}
