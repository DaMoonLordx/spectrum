import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../social/domain/social_entities.dart';
import '../social/presentation/social_controller.dart';

/// Mantiene al día el widget de la pantalla principal (Android): las personas con
/// las que tienes más sintonía y las canciones que te mandaron.
/// Se actualiza al abrir la app, al volver a ella y cada 15 minutos mientras siga viva.
class HomeWidgetService with WidgetsBindingObserver {
  HomeWidgetService(this._hub);

  final SocialController _hub;

  static const _channel = MethodChannel('spectrum/widget');
  static const _every = Duration(minutes: 15);

  Timer? _timer;
  String? _userId;
  bool _busy = false;

  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void bind(String? userId) {
    _userId = userId;
    _timer?.cancel();
    _timer = null;
    if (!supported) return;
    WidgetsBinding.instance.removeObserver(this);
    if (userId == null) {
      _push(null); // sin sesión: el widget vuelve a pedir que abras la app
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    refresh();
    _timer = Timer.periodic(_every, (_) => refresh());
  }

  /// ¿Ya hay un widget de Spectrum en alguna pantalla de inicio?
  Future<bool> hasWidget() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasWidget') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Pide a Android agregar el widget (ventana del sistema). False si el launcher
  /// no lo permite y hay que ponerlo a mano.
  Future<bool> requestPin() async {
    if (!supported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('pinWidget') ?? false;
      if (ok) refresh(); // que nazca con datos
      return ok;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  /// Recalcula y manda los datos al widget.
  Future<void> refresh() async {
    if (!supported || _userId == null || _busy || !_hub.isActive) return;
    _busy = true;
    try {
      // Sintonía: una canción en común pesa más que un artista (igual que en Coincidencias).
      final tune = <String, _Tune>{};
      try {
        for (final c in await _hub.coincidences()) {
          final t = tune[c.friendId] ??= _Tune(c.friendName);
          c.isSameSong ? t.songs++ : t.artists++;
        }
      } catch (e) {
        debugPrint('Widget (coincidencias): $e');
      }
      final ranking = tune.values.toList()..sort((a, b) => b.score.compareTo(a.score));

      var received = <ReceivedSong>[];
      try {
        received = await _hub.receivedSongs(limit: 2);
      } catch (e) {
        debugPrint('Widget (canciones recibidas): $e');
      }

      final top = ranking.isEmpty ? 1 : ranking.first.score;
      final data = {
        'people': [
          for (final t in ranking.take(3))
            {'name': t.name, 'detail': t.detail, 'ratio': t.score / top},
        ],
        'songs': [
          for (final r in received)
            {
              'title': r.song.title,
              'artist': r.song.artist,
              'from': r.from,
              'url': r.song.spotifyUrl,
            },
        ],
        'updated': DateTime.now().millisecondsSinceEpoch,
      };
      // Las portadas las baja la app (un widget no puede bajar imágenes por sí solo).
      final covers = [for (final r in received.take(2)) await _download(r.song.coverUrl)];
      await _push(jsonEncode(data), covers);
    } catch (e) {
      debugPrint('Widget: $e');
    } finally {
      _busy = false;
    }
  }

  /// Baja una imagen pequeña (máx. 600 KB). Null si falla: el widget pone un degradado.
  Future<Uint8List?> _download(String? url) async {
    if (url == null || url.isEmpty) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in res) {
        bytes.add(chunk);
        if (bytes.length > 600 * 1024) return null;
      }
      return bytes.takeBytes();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _push(String? json, [List<Uint8List?> covers = const []]) async {
    try {
      await _channel.invokeMethod<bool>('update', {'json': json, 'covers': covers});
    } on PlatformException {
      // Sin widget en esta pantalla de inicio: nada que hacer.
    } on MissingPluginException {
      // Compilación sin la parte de Android.
    }
  }
}

class _Tune {
  _Tune(this.name);

  final String name;
  int songs = 0;
  int artists = 0;

  int get score => songs * 3 + artists;

  String get detail {
    final parts = [
      if (songs > 0) '$songs ${songs == 1 ? 'canción' : 'canciones'}',
      if (artists > 0) '$artists ${artists == 1 ? 'artista' : 'artistas'}',
    ];
    return parts.join(' · ');
  }
}
