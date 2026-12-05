import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/pill_segments.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../domain/entities/client_entities.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../widgets/profile_pickers.dart';
import '../controllers/profile_controller.dart';
import '../../../music/presentation/music_connect_page.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/widgets/setting_tiles.dart';

/// Formulario del CLIENTE: géneros, artistas y canciones reales (Spotify),
/// minijuegos y dificultad.
class MusicPreferencesPage extends StatefulWidget {
  const MusicPreferencesPage({super.key});

  @override
  State<MusicPreferencesPage> createState() => _MusicPreferencesPageState();
}

class _MusicPreferencesPageState extends State<MusicPreferencesPage> {
  late List<String> _genres;
  late List<String> _artists;
  late List<SharedSong> _songs;
  late List<GameType> _games;
  late GameDifficulty _difficulty;
  bool _genresError = false;

  @override
  void initState() {
    super.initState();
    final p = Injector.profile.profile;
    _genres = [...p.genres];
    _artists = [...p.artists];
    _songs = [...p.songs];
    _games = [...p.favoriteGames];
    _difficulty = p.difficulty;
  }

  void _toggleGenre(String genre, bool select) {
    if (select && _genres.length >= MusicProfile.maxGenres) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Puedes elegir hasta 5 géneros')),
      );
      return;
    }
    setState(() {
      select ? _genres.add(genre) : _genres.remove(genre);
      _genresError = _genres.isEmpty;
    });
  }

  Future<void> _save() async {
    setState(() => _genresError = _genres.isEmpty);
    if (_genres.isEmpty) return;
    await Injector.player.stop();
    try {
      await Injector.profile.update((c) => c.copyWith(
            genres: _genres,
            artists: _artists,
            songs: _songs,
            favoriteGames: _games,
            difficulty: _difficulty,
            clearMusicService: true,
          ));
    } on ProfileSaveException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Preferencias guardadas')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SubPage(
      title: 'Preferencias musicales',
      bottom: GradientButton(label: 'Guardar preferencias', onPressed: _save),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BlockTitle('Géneros', hint: 'elige hasta 5'),
          GenrePicker(selected: _genres, onChanged: _toggleGenre),
          if (_genresError)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Elige al menos un género',
                  style: TextStyle(color: p.danger)),
            ),
          const BlockTitle('Artistas favoritos'),
          ArtistPicker(
            selected: _artists,
            onChanged: (list) => setState(() => _artists = list),
          ),
          const BlockTitle('Canciones favoritas', hint: 'hasta 6'),
          SongPicker(
            songs: _songs,
            maxSongs: MusicProfile.maxSongs,
            onChanged: (list) => setState(() => _songs = list),
          ),
          const BlockTitle('Minijuegos favoritos'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in GameType.values)
                PillChip(
                  label: g.title,
                  selected: _games.contains(g),
                  onTap: () => setState(
                      () => _games.contains(g) ? _games.remove(g) : _games.add(g)),
                ),
            ],
          ),
          const BlockTitle('Dificultad de los juegos'),
          PillSegments<GameDifficulty>(
            options: GameDifficulty.values,
            selected: _difficulty,
            labelOf: (d) => d.label,
            onChanged: (d) => setState(() => _difficulty = d),
          ),
          const SizedBox(height: 20),
          SettingTile(
            title: '🎧 Tu app de música',
            subtitle: Injector.lastfm.isConnected
                ? 'Conectada con ListenBrainz (${Injector.lastfm.username})'
                : 'Conéctala para comparar lo que realmente escuchas',
            onTap: () async {
              await AppNav.push(context, const MusicConnectPage());
              if (!mounted) return;
              // Por si allá se importaron artistas y canciones de Last.fm.
              final p = Injector.profile.profile;
              setState(() {
                _artists = [...p.artists];
                _songs = [...p.songs];
              });
            },
          ),
          const SizedBox(height: 12),
          Text('Canciones y artistas de Spotify. El audio de 30 s lo pone Deezer.',
              style: TextStyle(color: p.textMuted, fontSize: 13)),
        ],
      ),
    );
  }
}
