import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../data/deezer_audio.dart';
import '../data/music_models.dart';

/// Reproduce el audio de 30 s de las canciones de Spotify (el audio lo pone
/// Deezer, buscando la misma grabación). Solo suena una canción a la vez.
class PreviewPlayer extends ChangeNotifier {
  PreviewPlayer(this._audio) {
    _sub = _player.onPlayerComplete.listen((_) {
      _current = null;
      notifyListeners();
    });
  }

  final DeezerAudio _audio;
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<void>? _sub;

  SharedSong? _current;
  bool _loading = false;

  /// Se llama cuando una canción empieza a sonar (para "Coincidencias").
  void Function(SharedSong song)? onListen;

  /// Canción que está sonando (o cargando).
  SharedSong? get current => _current;
  bool get isLoading => _loading;

  bool isPlaying(SharedSong song) => _current == song;

  /// Pulsar sobre la que suena la detiene; sobre otra, cambia de canción.
  /// Devuelve un mensaje de error o null si todo bien.
  Future<String?> toggle(SharedSong song) async {
    if (_current == song) {
      await stop();
      return null;
    }
    return play(song);
  }

  /// [record] = false para que no cuente como escucha (por ejemplo en los
  /// juegos, donde la canción la elige la app).
  Future<String?> play(SharedSong song, {bool record = true}) async {
    await _player.stop();
    _current = song;
    _loading = true;
    notifyListeners();
    String? error;
    try {
      var url = song.previewUrl;
      try {
        if (url == null) throw StateError('sin audio');
        await _player.play(UrlSource(url));
      } catch (_) {
        // No tenía audio o el enlace caducó: se busca uno nuevo.
        url = await _audio.previewFor(song);
        if (url == null) {
          error = 'Esta canción no tiene audio de muestra';
        } else if (_current == song) {
          await _player.play(UrlSource(url));
        }
      }
    } on MusicApiException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('Audio: $e');
      error = 'No se pudo reproducir la canción';
    }
    _loading = false;
    if (error != null && _current == song) _current = null;
    notifyListeners();
    if (error == null && record && _current == song) onListen?.call(song);
    return error;
  }

  Future<void> stop() async {
    _current = null;
    _loading = false;
    notifyListeners();
    await _player.stop();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player.dispose();
    super.dispose();
  }
}

/// Botón ▶/■ para escuchar 30 s de una canción real.
class PlayPreviewButton extends StatelessWidget {
  const PlayPreviewButton({super.key, required this.song, this.color, this.size = 32});

  final SharedSong song;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final player = Injector.player;
    final c = color ?? context.palette.highlight;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final playing = player.isPlaying(song);
        if (playing && player.isLoading) {
          return SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                width: size * 0.6,
                height: size * 0.6,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: c),
              ),
            ),
          );
        }
        return IconButton(
          tooltip: playing ? 'Detener' : 'Escuchar 30 segundos',
          icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: c, size: size),
          onPressed: () async {
            final messenger = ScaffoldMessenger.maybeOf(context);
            final error = await player.toggle(song);
            if (error != null) {
              messenger
                ?..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(error)));
            }
          },
        );
      },
    );
  }
}

/// Abre un enlace de Spotify (la app si está instalada, si no la web).
Future<void> openSpotifyLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok) {
    messenger?.showSnackBar(const SnackBar(content: Text('No se pudo abrir Spotify')));
  }
}

/// Enlace de un artista en Spotify. Con el id abre su página; sin él, la búsqueda.
String spotifyArtistLink(String name, {String? id}) => id == null
    ? 'https://open.spotify.com/search/${Uri.encodeComponent(name)}/artists'
    : 'https://open.spotify.com/artist/$id';

/// Botón para abrir la canción en Spotify (app o web).
class OpenInSpotifyButton extends StatelessWidget {
  const OpenInSpotifyButton({super.key, required this.song, this.color, this.size = 24});

  final SharedSong song;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Abrir en Spotify',
      iconSize: size,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: size + 14, height: size + 14),
      icon: Icon(Icons.open_in_new, color: color ?? context.palette.textMuted),
      onPressed: () => openSpotifyLink(context, song.spotifyUrl),
    );
  }
}

/// Portada real de la canción (o un degradado si no hay imagen).
class SongCover extends StatelessWidget {
  const SongCover({super.key, required this.song, this.size = 48, this.radius = 14});

  final SharedSong song;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return NetworkSquare(
      url: song.coverUrl,
      seed: song.title,
      size: size,
      radius: radius,
      icon: Icons.music_note,
    );
  }
}

/// Imagen cuadrada de internet con respaldo en degradado.
class NetworkSquare extends StatelessWidget {
  const NetworkSquare({
    super.key,
    required this.url,
    required this.seed,
    this.size = 48,
    this.radius = 14,
    this.icon = Icons.music_note,
  });

  final String? url;
  final String seed;
  final double size;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.gradientFor(seed),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.45),
    );
    final link = url;
    if (link == null || link.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        link,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
