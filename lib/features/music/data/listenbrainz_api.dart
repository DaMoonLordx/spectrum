import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../dashboard/domain/entities/dashboard_entities.dart';
import 'music_models.dart';

/// Una canción que la persona escuchó (un "scrobble").
class Scrobble {
  const Scrobble({required this.song, this.playedAt, this.nowPlaying = false});

  final SharedSong song;

  /// null si está sonando ahora mismo.
  final DateTime? playedAt;
  final bool nowPlaying;
}

/// Artista o canción más escuchada, con cuántas veces.
class TopItem {
  const TopItem({required this.name, required this.plays, this.artist});

  final String name;
  final int plays;

  /// Solo en canciones: el artista.
  final String? artist;
}

/// API de ListenBrainz (https://listenbrainz.org), de MetaBrainz: gratuita,
/// abierta y **sin clave** para leer el historial público de cualquier persona.
///
/// Reemplaza a Last.fm. ListenBrainz recibe lo que cada quien escucha en
/// Spotify (conectándolo en listenbrainz.org → Conectar servicios), en
/// YouTube Music, Apple Music, Deezer u otras apps (con un "scrobbler" como
/// Pano Scrobbler en Android) y también puede importar el historial de Last.fm.
///
/// No hay flujo de autorización: la persona escribe su usuario y se verifica
/// que exista. (Su perfil de escuchas es público por defecto.)
class ListenBrainzApi {
  ListenBrainzApi({http.Client? client, String base = _defaultBase})
      : _client = client ?? http.Client(),
        _base = base;

  static const _defaultBase = 'https://api.listenbrainz.org/1';
  static const profileUrl = 'https://listenbrainz.org/settings/music-services/details/';
  /// Las cuentas de ListenBrainz son cuentas de MusicBrainz: se crean aquí.
  static const joinUrl = 'https://musicbrainz.org/register';
  static const loginUrl = 'https://listenbrainz.org/login/';


  final http.Client _client;
  final String _base;

  /// No necesita claves.
  bool get isConfigured => true;

  // ------------------------------------------------------------- conectar

  /// Comprueba que el usuario existe y devuelve su nombre tal como lo escribió
  /// ListenBrainz.
  Future<String> verifyUser(String username) async {
    final name = username.trim();
    if (name.length < 2) throw MusicApiException('Escribe tu usuario de ListenBrainz');
    await _get('/user/${Uri.encodeComponent(name)}/listen-count');
    return name;
  }

  // ------------------------------------------------------------- escuchas

  /// Lo último que escuchó, con lo que suena ahora mismo (si hay) al principio.
  Future<List<Scrobble>> recentTracks(String user, {int limit = 200}) async {
    final u = Uri.encodeComponent(user);
    // "Sonando ahora" es opcional: si falla, igual se carga el historial.
    final results = await Future.wait([
      _get('/user/$u/playing-now').then<Map<String, dynamic>?>((v) => v).catchError(
        (Object e) {
          debugPrint('ListenBrainz (sonando ahora): $e');
          return null;
        },
      ),
      _get('/user/$u/listens', {'count': '$limit'}),
    ]);
    final out = <Scrobble>[];
    for (final l in _listens(results[0])) {
      final song = _song(l);
      if (song != null) {
        out.add(Scrobble(song: song, nowPlaying: true));
        break; // solo una canción puede sonar a la vez
      }
    }
    for (final l in _listens(results[1])) {
      final song = _song(l);
      if (song == null) continue;
      final ts = l['listened_at'];
      out.add(Scrobble(
        song: song,
        playedAt: ts is num
            ? DateTime.fromMillisecondsSinceEpoch(ts.toInt() * 1000, isUtc: true).toLocal()
            : null,
      ));
    }
    return out;
  }

  /// Artistas más escuchados. [period] se acepta con los nombres de siempre:
  /// 7day, 1month, 3month, 6month, 12month, overall.
  ///
  /// ListenBrainz calcula estas estadísticas cada cierto tiempo y las cuentas
  /// nuevas tardan en tenerlas (responde "sin datos"). En ese caso se cuentan
  /// directamente las últimas escuchas de la persona.
  Future<List<TopItem>> topArtists(String user,
      {String period = '1month', int limit = 30}) async {
    try {
      final json = await _get('/stats/user/${Uri.encodeComponent(user)}/artists',
          {'range': _range(period), 'count': '$limit'});
      final list = (json?['payload'] as Map?)?['artists'];
      final fromStats = [
        if (list is List)
          for (final a in list.whereType<Map>())
            if ('${a['artist_name'] ?? ''}'.isNotEmpty)
              TopItem(
                  name: '${a['artist_name']}',
                  plays: int.tryParse('${a['listen_count']}') ?? 0),
      ];
      if (fromStats.isNotEmpty) return fromStats;
    } on MusicApiException catch (e) {
      debugPrint('ListenBrainz (estadísticas de artistas): ${e.message}');
    }
    return _artistsFromListens(user, period, limit);
  }

  /// Canciones más escuchadas (con el mismo respaldo que [topArtists]).
  Future<List<TopItem>> topTracks(String user,
      {String period = '1month', int limit = 20}) async {
    try {
      final json = await _get('/stats/user/${Uri.encodeComponent(user)}/recordings',
          {'range': _range(period), 'count': '$limit'});
      final list = (json?['payload'] as Map?)?['recordings'];
      final fromStats = [
        if (list is List)
          for (final t in list.whereType<Map>())
            if ('${t['track_name'] ?? ''}'.isNotEmpty)
              TopItem(
                name: '${t['track_name']}',
                plays: int.tryParse('${t['listen_count']}') ?? 0,
                artist: t['artist_name'] as String?,
              ),
      ];
      if (fromStats.isNotEmpty) return fromStats;
    } on MusicApiException catch (e) {
      debugPrint('ListenBrainz (estadísticas de canciones): ${e.message}');
    }
    return _tracksFromListens(user, period, limit);
  }

  // ------------------------------------------- respaldo: contar las escuchas

  final Map<String, ({DateTime at, List<Map> listens})> _listenCache = {};

  /// Hasta 1000 escuchas recientes (se guardan 1 minuto para no repetir).
  Future<List<Map>> _recentListens(String user) async {
    final cached = _listenCache[user];
    if (cached != null && DateTime.now().difference(cached.at) < const Duration(minutes: 1)) {
      return cached.listens;
    }
    final json = await _get(
        '/user/${Uri.encodeComponent(user)}/listens', {'count': '1000'});
    final listens = _listens(json);
    _listenCache[user] = (at: DateTime.now(), listens: listens);
    return listens;
  }

  static Duration? _window(String period) => switch (period) {
        '7day' => const Duration(days: 7),
        '1month' => const Duration(days: 30),
        '3month' => const Duration(days: 90),
        '6month' => const Duration(days: 182),
        '12month' => const Duration(days: 365),
        _ => null, // overall
      };

  /// Las escuchas del periodo; si en ese periodo no hay ninguna, todas las
  /// recientes (mejor algo de lo último que nada).
  Future<List<Map>> _listensIn(String user, String period) async {
    final all = await _recentListens(user);
    final window = _window(period);
    if (window == null) return all;
    final since = DateTime.now().subtract(window).millisecondsSinceEpoch ~/ 1000;
    final inside = [
      for (final l in all)
        if (l['listened_at'] is num && (l['listened_at'] as num) >= since) l,
    ];
    return inside.isNotEmpty ? inside : all;
  }

  Future<List<TopItem>> _artistsFromListens(String user, String period, int limit) async {
    final counts = <String, int>{};
    final names = <String, String>{};
    for (final l in await _listensIn(user, period)) {
      final meta = l['track_metadata'];
      final name = meta is Map ? '${meta['artist_name'] ?? ''}'.trim() : '';
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      names.putIfAbsent(key, () => name);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [
      for (final k in keys.take(limit)) TopItem(name: names[k]!, plays: counts[k]!),
    ];
  }

  Future<List<TopItem>> _tracksFromListens(String user, String period, int limit) async {
    final counts = <String, int>{};
    final first = <String, SharedSong>{};
    for (final l in await _listensIn(user, period)) {
      final song = _song(l);
      if (song == null) continue;
      final key = song.key;
      first.putIfAbsent(key, () => song);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [
      for (final k in keys.take(limit))
        TopItem(name: first[k]!.title, plays: counts[k]!, artist: first[k]!.artist),
    ];
  }

  // ------------------------------------------------------------ utilidades

  static String _range(String period) => switch (period) {
        '7day' => 'week',
        '1month' => 'month',
        '3month' => 'quarter',
        '6month' => 'half_yearly',
        '12month' => 'year',
        'overall' => 'all_time',
        _ => period,
      };

  static List<Map> _listens(Map<String, dynamic>? json) {
    final list = (json?['payload'] as Map?)?['listens'];
    return list is List ? list.whereType<Map>().toList() : const [];
  }

  static SharedSong? _song(Map listen) {
    final meta = listen['track_metadata'];
    if (meta is! Map) return null;
    final title = '${meta['track_name'] ?? ''}'.trim();
    final artist = '${meta['artist_name'] ?? ''}'.trim();
    if (title.isEmpty || artist.isEmpty) return null;
    return SharedSong(title: title, artist: artist, coverUrl: _cover(meta));
  }

  /// Portada desde Cover Art Archive, si ListenBrainz conoce el álbum.
  static String? _cover(Map meta) {
    final info = meta['additional_info'];
    final mapping = meta['mbid_mapping'];
    final mbid = (mapping is Map ? mapping['caa_release_mbid'] ?? mapping['release_mbid'] : null) ??
        (info is Map ? info['release_mbid'] : null);
    if (mbid is! String || mbid.isEmpty) return null;
    return 'https://coverartarchive.org/release/$mbid/front-250';
  }

  /// null cuando ListenBrainz responde 204 (sin datos todavía).
  Future<Map<String, dynamic>?> _get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$_base$path').replace(queryParameters: query);
    http.Response res;
    try {
      res = await _client
          .get(uri, headers: {'User-Agent': 'Spectrum/1.0'})
          .timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw MusicApiException('ListenBrainz tardó demasiado. Revisa tu conexión');
    } catch (e) {
      debugPrint('ListenBrainz: $e');
      throw MusicApiException('Sin conexión a internet. Inténtalo de nuevo');
    }
    switch (res.statusCode) {
      case 204:
        return null;
      case 404:
        throw MusicApiException('No existe ese usuario de ListenBrainz');
      case 429:
        throw MusicApiException('Demasiadas consultas a ListenBrainz. Espera un momento');
    }
    if (res.statusCode >= 400) {
      throw MusicApiException('ListenBrainz no respondió (${res.statusCode})');
    }
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    throw MusicApiException('Respuesta inválida de ListenBrainz');
  }
}
