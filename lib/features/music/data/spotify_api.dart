import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import 'music_models.dart';

/// Catálogo musical REAL con la API oficial de Spotify
/// (https://developer.spotify.com/documentation/web-api).
///
/// Usa el flujo "Client Credentials": la app se identifica con SUS claves
/// (las de la cuenta Premium que creó la app) y las personas que usan
/// Spectrum no tienen que iniciar sesión en Spotify ni tener Premium.
///
/// Límites actuales del modo desarrollo de Spotify que se tienen en cuenta:
/// - la búsqueda devuelve máximo 10 resultados por llamada (se pide en páginas);
/// - ya no hay listas de éxitos ni audio de 30 s: los "éxitos" se buscan por
///   año y género, y el audio lo pone Deezer (ver `deezer_audio.dart`).
class SpotifyApi {
  SpotifyApi({
    String clientId = AppConfig.spotifyClientId,
    String clientSecret = AppConfig.spotifyClientSecret,
    http.Client? client,
  })  : _clientId = clientId,
        _clientSecret = clientSecret,
        _client = client ?? http.Client();

  static const _api = 'https://api.spotify.com/v1';
  static const _pageSize = 10; // máximo permitido en modo desarrollo
  static const _cacheFor = Duration(minutes: 10);

  /// País para los resultados (canciones disponibles en México).
  static const market = 'MX';

  final String _clientId;
  final String _clientSecret;
  final http.Client _client;

  String? _token;
  DateTime _tokenExpires = DateTime(2000);
  final Map<String, ({DateTime at, Map<String, dynamic> data})> _cache = {};

  bool get isConfigured => _clientId.isNotEmpty && _clientSecret.isNotEmpty;

  // ------------------------------------------------------------- canciones

  /// Busca canciones reales por título, artista o álbum.
  Future<List<SharedSong>> searchTracks(String query, {int limit = 20}) {
    final q = query.trim();
    if (q.isEmpty) return Future.value(const []);
    return _searchTracks(q, limit);
  }

  /// Canciones populares recientes. Con [genre] se limitan a ese género.
  /// (Spotify ya no da listas de éxitos al modo desarrollo: se buscan las
  /// canciones de este año y el anterior, que el buscador ordena por
  /// popularidad.)
  Future<List<SharedSong>> trendingTracks({MusicGenre? genre, int limit = 30}) {
    final year = DateTime.now().year;
    final q = [
      'year:${year - 1}-$year',
      if (genre != null) 'genre:"${genre.query}"',
    ].join(' ');
    return _searchTracks(q, limit);
  }

  /// Canciones populares de un rango de años (para "¿En qué año salió?" y
  /// para variar los juegos con otras décadas).
  Future<List<SharedSong>> tracksBetween(int from, int to,
      {MusicGenre? genre, int limit = 10}) {
    final q = [
      'year:$from-$to',
      if (genre != null) 'genre:"${genre.query}"',
    ].join(' ');
    return _searchTracks(q, limit);
  }

  /// Canciones de un artista (para "El intruso").
  Future<List<SharedSong>> tracksByArtist(String artist, {int limit = 10}) =>
      _searchTracks('artist:"$artist"', limit);

  /// Datos de una canción por su id de Spotify.
  Future<SharedSong?> track(String id) async {
    final json = await _get('/tracks/$id', {'market': market});
    return _track(json);
  }

  // -------------------------------------------------------------- artistas

  Future<List<MusicArtist>> searchArtists(String query, {int limit = 10}) {
    final q = query.trim();
    if (q.isEmpty) return Future.value(const []);
    return _searchArtists(q, limit);
  }

  /// Artistas populares. Con [genre], de ese género. Sin género se mezclan
  /// varios para que siempre haya sugerencias (el filtro de año de Spotify no
  /// sirve para buscar artistas, por eso antes la lista salía vacía).
  Future<List<MusicArtist>> trendingArtists({MusicGenre? genre, int limit = 10}) async {
    if (genre != null) return _searchArtists('genre:"${genre.query}"', limit);

    const genres = ['pop', 'latin', 'rock', 'hip hop', 'reggaeton', 'regional mexican'];
    final perGenre = (limit / 3).ceil().clamp(3, 8);
    final lists = await Future.wait([
      for (final g in genres)
        _searchArtists('genre:"$g"', perGenre)
            .catchError((Object _) => <MusicArtist>[]),
    ]);
    // Se intercalan para que haya variedad desde los primeros resultados.
    final out = <MusicArtist>[];
    for (var i = 0; i < perGenre; i++) {
      for (final l in lists) {
        if (i < l.length && !out.any((a) => a.id == l[i].id)) out.add(l[i]);
      }
    }
    if (out.isNotEmpty) return out.take(limit).toList();

    // Último recurso: unos artistas muy conocidos, buscados por nombre.
    const known = [
      'Bad Bunny', 'Taylor Swift', 'Peso Pluma', 'Karol G', 'Feid',
      'The Weeknd', 'Drake', 'Shakira', 'Coldplay', 'Billie Eilish',
    ];
    final found = await Future.wait([
      for (final n in known)
        _searchArtists(n, 1).catchError((Object _) => <MusicArtist>[]),
    ]);
    for (final l in found) {
      if (l.isNotEmpty && !out.any((a) => a.id == l.first.id)) out.add(l.first);
    }
    return out.take(limit).toList();
  }

  // ------------------------------------------------------------ utilidades

  Future<List<SharedSong>> _searchTracks(String q, int limit) async {
    final out = <SharedSong>[];
    for (var offset = 0; offset < limit; offset += _pageSize) {
      final json = await _get('/search', {
        'q': q,
        'type': 'track',
        'market': market,
        'limit': '$_pageSize',
        'offset': '$offset',
      });
      final items = (json['tracks'] as Map?)?['items'];
      if (items is! List || items.isEmpty) break;
      for (final t in items.whereType<Map>()) {
        final song = _track(t);
        if (song != null && !out.contains(song)) out.add(song);
      }
      if (items.length < _pageSize) break;
    }
    return out.take(limit).toList();
  }

  Future<List<MusicArtist>> _searchArtists(String q, int limit) async {
    final out = <MusicArtist>[];
    for (var offset = 0; offset < limit; offset += _pageSize) {
      final json = await _get('/search', {
        'q': q,
        'type': 'artist',
        'market': market,
        'limit': '$_pageSize',
        'offset': '$offset',
      });
      final items = (json['artists'] as Map?)?['items'];
      if (items is! List || items.isEmpty) break;
      for (final a in items.whereType<Map>()) {
        if (a['id'] == null || '${a['name'] ?? ''}'.isEmpty) continue;
        if (out.any((x) => x.id == '${a['id']}')) continue;
        out.add(MusicArtist(
          id: '${a['id']}',
          name: '${a['name']}',
          pictureUrl: _image(a['images']),
        ));
      }
      if (items.length < _pageSize) break;
    }
    return out.take(limit).toList();
  }

  /// La imagen mediana (Spotify las manda de mayor a menor).
  static String? _image(Object? images) {
    if (images is! List || images.isEmpty) return null;
    final pick = images.length > 1 ? images[1] : images.first;
    return pick is Map ? pick['url'] as String? : null;
  }

  static SharedSong? _track(Map<dynamic, dynamic> t) {
    final artists = t['artists'];
    final title = '${t['name'] ?? ''}'.trim();
    if (t['id'] == null || title.isEmpty || artists is! List || artists.isEmpty) {
      return null;
    }
    final first = artists.first;
    final album = t['album'];
    final ids = t['external_ids'];
    return SharedSong(
      id: '${t['id']}',
      title: title,
      artist: first is Map ? '${first['name'] ?? ''}' : '',
      artistId: first is Map && first['id'] != null ? '${first['id']}' : null,
      isrc: ids is Map ? ids['isrc'] as String? : null,
      coverUrl: album is Map ? _image(album['images']) : null,
      year: album is Map
          ? int.tryParse('${album['release_date'] ?? ''}'.split('-').first)
          : null,
    );
  }

  /// Pide (o reutiliza) el token de la app. Dura una hora.
  Future<String> _accessToken() async {
    final current = _token;
    if (current != null && DateTime.now().isBefore(_tokenExpires)) return current;
    if (!isConfigured) {
      throw MusicApiException(
          'Falta configurar Spotify. Corre la app con SPOTIFY_CLIENT_ID y '
          'SPOTIFY_CLIENT_SECRET (ver SPOTIFY.md)');
    }
    final basic = base64Encode(utf8.encode('$_clientId:$_clientSecret'));
    final res = await _send(() => _client.post(
          Uri.parse('https://accounts.spotify.com/api/token'),
          headers: {
            'Authorization': 'Basic $basic',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: 'grant_type=client_credentials',
        ));
    if (res.statusCode == 400 || res.statusCode == 401) {
      throw MusicApiException('Las claves de Spotify no son válidas. Revisa SPOTIFY.md');
    }
    if (res.statusCode != 200) {
      throw MusicApiException('Spotify no dio acceso (${res.statusCode})');
    }
    final json = jsonDecode(res.body);
    final token = json is Map ? json['access_token'] as String? : null;
    if (token == null) throw MusicApiException('Spotify no dio acceso');
    final seconds = json['expires_in'] is int ? json['expires_in'] as int : 3600;
    _token = token;
    _tokenExpires = DateTime.now().add(Duration(seconds: seconds - 60));
    return token;
  }

  Future<Map<String, dynamic>> _get(String path, Map<String, String> params,
      {bool retried = false}) async {
    final uri = Uri.parse('$_api$path').replace(queryParameters: params);
    final key = uri.toString();
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < _cacheFor) {
      return hit.data;
    }

    final token = await _accessToken();
    final res = await _send(
        () => _client.get(uri, headers: {'Authorization': 'Bearer $token'}));

    switch (res.statusCode) {
      case 200:
        break;
      case 401 when !retried:
        _token = null; // token vencido: se pide otro y se intenta de nuevo
        return _get(path, params, retried: true);
      case 403:
        throw MusicApiException(
            'Spotify negó el acceso. La cuenta dueña de la app necesita Premium activo');
      case 404:
        throw MusicApiException('No se encontró en Spotify');
      case 429:
        throw MusicApiException(
            'Spotify pidió esperar: demasiadas búsquedas seguidas. Intenta en un momento');
      default:
        throw MusicApiException('Spotify no respondió (${res.statusCode})');
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw MusicApiException('Respuesta inválida de Spotify');
    }
    _cache[key] = (at: DateTime.now(), data: decoded);
    return decoded;
  }

  /// Envía la petición con tiempo límite y errores de red en español.
  static Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw MusicApiException('Spotify tardó demasiado. Revisa tu conexión');
    } catch (e) {
      debugPrint('Spotify: $e');
      throw MusicApiException(kIsWeb
          ? 'Spotify no deja pedir el acceso desde el navegador. Corre la app en Android o Windows'
          : 'Sin conexión a internet. Inténtalo de nuevo');
    }
  }
}
