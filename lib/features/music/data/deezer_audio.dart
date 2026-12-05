import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../dashboard/domain/entities/dashboard_entities.dart';
import 'music_models.dart';

/// Audio de 30 s para las canciones de Spotify.
///
/// Spotify ya no entrega audio de muestra a las apps en modo desarrollo, así
/// que se busca la MISMA grabación en Deezer usando su código ISRC (viene de
/// Spotify). Si no hay ISRC, se busca por título y artista.
/// La API pública de Deezer no pide clave ni cuenta.
class DeezerAudio {
  DeezerAudio({http.Client? client}) : _client = client ?? http.Client();

  static const _base = 'https://api.deezer.com';
  final http.Client _client;

  /// Enlace del audio de 30 s, o null si Deezer no tiene esa canción.
  Future<String?> previewFor(SharedSong song) async {
    final isrc = song.isrc;
    if (isrc != null && isrc.isNotEmpty) {
      final byIsrc = await _get('/track/isrc:${Uri.encodeComponent(isrc)}');
      final url = _preview(byIsrc);
      if (url != null) return url;
    }
    final found = await _get(
        '/search?q=${Uri.encodeQueryComponent('artist:"${song.artist}" track:"${song.title}"')}&limit=1');
    final data = found?['data'];
    if (data is List && data.isNotEmpty && data.first is Map) {
      return _preview(data.first as Map);
    }
    return null;
  }

  /// Rellena el audio de varias canciones a la vez (para los juegos).
  Future<List<SharedSong>> withPreviews(List<SharedSong> songs) async {
    final urls = await Future.wait(songs.map((s) async {
      try {
        return await previewFor(s);
      } on MusicApiException {
        return null;
      }
    }));
    return [
      for (var i = 0; i < songs.length; i++) songs[i].withPreview(urls[i]),
    ];
  }

  static String? _preview(Map<dynamic, dynamic>? track) {
    final url = '${track?['preview'] ?? ''}';
    return url.startsWith('http') ? url : null;
  }

  /// null = Deezer no la encontró.
  Future<Map<String, dynamic>?> _get(String pathAndQuery) async {
    http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$_base$pathAndQuery'))
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw MusicApiException('El audio tardó demasiado. Revisa tu conexión');
    } catch (e) {
      debugPrint('Deezer: $e');
      throw MusicApiException(kIsWeb
          ? 'El audio no funciona en el navegador. Corre la app en Android o Windows'
          : 'Sin conexión a internet. Inténtalo de nuevo');
    }
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic> || decoded['error'] != null) return null;
    return decoded;
  }
}
