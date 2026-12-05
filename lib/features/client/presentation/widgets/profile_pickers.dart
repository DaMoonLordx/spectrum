import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../domain/music_catalog.dart';
import '../../../music/presentation/music_search_sheet.dart';
import '../../../music/presentation/artist_avatar.dart';
import '../../../music/presentation/preview_player.dart';

/// Chips con géneros reales de Spotify (selección múltiple; el límite lo
/// controla quien lo usa).
class GenrePicker extends StatelessWidget {
  const GenrePicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<String> selected;
  final void Function(String genre, bool select) onChanged;

  @override
  Widget build(BuildContext context) {
    final names = [for (final g in MusicCatalog.genres) g.name];
    // Si tenías guardado un género que ya no está en la lista, se sigue viendo.
    for (final g in selected) {
      if (!names.contains(g)) names.add(g);
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final g in names)
          PillChip(
            label: g,
            selected: selected.contains(g),
            onTap: () => onChanged(g, !selected.contains(g)),
          ),
      ],
    );
  }
}

/// Artistas favoritos con su foto real (Spotify) + botón "+" que busca en
/// Spotify. Tocar un artista lo quita.
class ArtistPicker extends StatelessWidget {
  const ArtistPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  Future<void> _add(BuildContext context) async {
    final artist = await pickRealArtist(context, exclude: selected);
    if (artist == null) return;
    onChanged([...selected, artist.name]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 6,
      runSpacing: 14,
      children: [
        for (final a in selected)
          ArtistTile(
            name: a,
            badgeIcon: Icons.close,
            onTap: () => onChanged(selected.where((x) => x != a).toList()),
          ),
        InkResponse(
          onTap: () => _add(context),
          radius: 45,
          child: SizedBox(
            width: 80,
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.highlight, width: 2),
                  ),
                  child: Icon(Icons.add, color: p.highlight, size: 30),
                ),
                const SizedBox(height: 6),
                Text('Añadir',
                    style: TextStyle(fontSize: 13, color: p.highlight, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tarjetas de canciones favoritas (de Spotify, con portada y audio) + tarjeta "+".
class SongPicker extends StatelessWidget {
  const SongPicker({
    super.key,
    required this.songs,
    required this.onChanged,
    required this.maxSongs,
  });

  final List<SharedSong> songs;
  final ValueChanged<List<SharedSong>> onChanged;
  final int maxSongs;

  Future<void> _add(BuildContext context) async {
    final song = await pickRealSong(
      context,
      title: 'Añadir canción favorita',
      exclude: songs,
    );
    if (song == null) return;
    onChanged([...songs, song]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        for (final s in songs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  SongCover(song: s, size: 46, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(s.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textMuted)),
                      ],
                    ),
                  ),
                  PlayPreviewButton(song: s, size: 28),
                  OpenInSpotifyButton(song: s, size: 22),
                  IconButton(
                    tooltip: 'Quitar',
                    color: p.textMuted,
                    icon: const Icon(Icons.close),
                    onPressed: () =>
                        onChanged(songs.where((x) => x != s).toList()),
                  ),
                ],
              ),
            ),
          ),
        if (songs.length < maxSongs)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _add(context),
              icon: Icon(Icons.add, color: p.highlight),
              label: Text('Buscar canción (${songs.length}/$maxSongs)'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                side: BorderSide(color: p.border),
              ),
            ),
          ),
      ],
    );
  }
}
