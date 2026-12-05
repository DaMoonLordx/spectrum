import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../client/domain/entities/client_entities.dart';
import '../../client/presentation/controllers/profile_controller.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';

void _say(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Añade o quita una canción real de tus favoritas (máximo 6).
Future<void> toggleFavoriteSong(BuildContext context, SharedSong song) async {
  final mine = Injector.profile.profile.songs;
  final adding = !mine.contains(song);
  if (adding && mine.length >= MusicProfile.maxSongs) {
    _say(context, 'Ya tienes ${MusicProfile.maxSongs} favoritas. Quita una en tu perfil');
    return;
  }
  try {
    await Injector.profile.update((c) => c.copyWith(
          songs: adding
              ? [...c.songs, song]
              : c.songs.where((s) => s != song).toList(),
        ));
  } on ProfileSaveException catch (e) {
    if (context.mounted) _say(context, e.message);
    return;
  }
  if (!context.mounted) return;
  _say(context, adding
      ? '"${song.title}" se añadió a tus favoritas'
      : '"${song.title}" ya no está en tus favoritas');
}

/// Añade o quita un artista real de tus favoritos.
Future<void> toggleFavoriteArtist(BuildContext context, String name) async {
  final adding = !Injector.profile.profile.artists.contains(name);
  try {
    await Injector.profile.update((c) => c.copyWith(
          artists: adding
              ? [...c.artists, name]
              : c.artists.where((a) => a != name).toList(),
        ));
  } on ProfileSaveException catch (e) {
    if (context.mounted) _say(context, e.message);
    return;
  }
  if (!context.mounted) return;
  _say(context, adding
      ? '$name se añadió a tus artistas favoritos'
      : '$name ya no está en tus favoritos');
}
