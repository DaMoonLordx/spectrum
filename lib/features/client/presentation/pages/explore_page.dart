import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../../music/data/music_models.dart';
import '../../domain/music_catalog.dart';
import '../../../music/presentation/favorite_actions.dart';
import '../../../music/presentation/preview_player.dart';
import 'match_detail_page.dart';

enum _ExploreFilter {
  trending('Tendencias'),
  forYou('Para ti');

  const _ExploreFilter(this.label);
  final String label;
}

/// Explorar: búsqueda real en Spotify, populares por género, artistas,
/// canciones (con audio de 30 s) y personas.
class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  int _request = 0;

  String _query = '';
  _ExploreFilter _filter = _ExploreFilter.trending;
  MusicGenre? _genre;

  final List<MusicGenre> _genres = MusicCatalog.genres;
  List<MusicArtist> _artists = [];
  List<SharedSong> _songs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQuery(String text) {
    setState(() => _query = text);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _reload);
  }

  /// Tus géneros favoritos (para "Para ti").
  List<MusicGenre> _myGenres() => [
        for (final name in Injector.profile.profile.genres)
          if (MusicCatalog.genreNamed(name) case final g?) g,
      ];

  Future<void> _reload() async {
    final id = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = Injector.music;
    try {
      final q = _query.trim();
      List<SharedSong> songs;
      List<MusicArtist> artists;
      if (q.isNotEmpty) {
        final r = await Future.wait([api.searchTracks(q), api.searchArtists(q)]);
        songs = r[0] as List<SharedSong>;
        artists = r[1] as List<MusicArtist>;
      } else {
        // null = populares de todos los géneros.
        var genres = <MusicGenre?>[];
        if (_genre != null) {
          genres = [_genre];
        } else if (_filter == _ExploreFilter.forYou) {
          genres = _myGenres().take(2).toList();
        }
        if (genres.isEmpty) genres = [null];
        songs = [];
        artists = [];
        for (final g in genres) {
          final r = await Future.wait([
            api.trendingTracks(genre: g, limit: genres.length > 1 ? 10 : 20),
            api.trendingArtists(genre: g, limit: 10),
          ]);
          for (final s in r[0] as List<SharedSong>) {
            if (!songs.contains(s)) songs.add(s);
          }
          for (final a in r[1] as List<MusicArtist>) {
            if (!artists.any((x) => x.id == a.id)) artists.add(a);
          }
        }
      }
      if (!mounted || id != _request) return;
      setState(() {
        _songs = songs;
        _artists = artists;
        _loading = false;
      });
    } on MusicApiException catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  String get _songsTitle {
    if (_query.trim().isNotEmpty) return 'Canciones';
    if (_genre != null) return 'Populares en ${_genre!.name}';
    if (_filter == _ExploreFilter.forYou) {
      return _myGenres().isEmpty
          ? 'Populares en Spotify (elige géneros en tu perfil)'
          : 'Populares de tus géneros';
    }
    return 'Populares en Spotify';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: Listenable.merge([Injector.profile, Injector.discovery]),
      builder: (context, _) {
        final profile = Injector.profile.profile;
        final q = _query.trim().toLowerCase();
        final people = Injector.discovery.all
            .where((m) =>
                q.isEmpty ||
                m.name.toLowerCase().contains(q) ||
                m.sharedTags.join(' ').toLowerCase().contains(q))
            .toList();

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const ScreenHeader(title: 'Explorar'),
              const SizedBox(height: 14),
              TextField(
                controller: _searchCtrl,
                onChanged: _onQuery,
                onSubmitted: (_) => _reload(),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar canciones, artistas o personas',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchCtrl.clear();
                            _onQuery('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in _ExploreFilter.values) ...[
                      PillChip(
                        label: f.label,
                        selected: _filter == f && _genre == null,
                        onTap: () {
                          setState(() {
                            _filter = f;
                            _genre = null;
                          });
                          _reload();
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              if (_genres.isNotEmpty) ...[
                const SectionLabelPlain('Géneros'),
                SizedBox(
                  height: 58,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _genres.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final g = _genres[i];
                      return _GenreTile(
                        label: g.name,
                        gradient: AppColors
                            .avatarGradients[i % AppColors.avatarGradients.length],
                        selected: _genre?.query == g.query,
                        onTap: () {
                          setState(() =>
                              _genre = _genre?.query == g.query ? null : g);
                          _reload();
                        },
                      );
                    },
                  ),
                ),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SizedBox(
                  height: 300,
                  child: EmptyState(
                    icon: Icons.wifi_off,
                    title: 'No se pudo cargar la música',
                    message: _error!,
                    actionLabel: 'Reintentar',
                    onAction: _reload,
                  ),
                )
              else ...[
                if (_artists.isEmpty && _songs.isEmpty && people.isEmpty)
                  SizedBox(
                    height: 300,
                    child: EmptyState(
                      icon: Icons.search_off,
                      title: 'Sin resultados',
                      message: 'Prueba con otro nombre o quita los filtros.',
                      actionLabel: 'Limpiar',
                      onAction: () {
                        _searchCtrl.clear();
                        setState(() {
                          _query = '';
                          _genre = null;
                          _filter = _ExploreFilter.trending;
                        });
                        _reload();
                      },
                    ),
                  ),
                if (_artists.isNotEmpty) ...[
                  const SectionLabelPlain('Artistas'),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final a in _artists)
                          Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: _ArtistBubble(
                              artist: a,
                              favorite: profile.artists.contains(a.name),
                              onTap: () => toggleFavoriteArtist(context, a.name),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_songs.isNotEmpty) ...[
                  SectionLabelPlain(_songsTitle),
                  for (final s in _songs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SpectrumCard(
                        radius: 24,
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            SongCover(song: s, size: 52),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800, fontSize: 16)),
                                  Text(s.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: p.textMuted)),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: profile.songs.contains(s)
                                  ? 'Quitar de favoritas'
                                  : 'Añadir a favoritas',
                              icon: Icon(
                                profile.songs.contains(s)
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: p.highlight,
                              ),
                              onPressed: () => toggleFavoriteSong(context, s),
                            ),
                            PlayPreviewButton(song: s),
                            OpenInSpotifyButton(song: s),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
              if (people.isNotEmpty) ...[
                const SectionLabelPlain('Personas con gustos similares'),
                Wrap(
                  spacing: 18,
                  runSpacing: 12,
                  children: [
                    for (final m in people)
                      InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => AppNav.push(context, MatchDetailPage(match: m)),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              UserAvatar(userId: m.id, name: m.name, size: 44),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m.name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  Text('${m.compatibility}%',
                                      style: TextStyle(color: p.highlight)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text('Canciones de Spotify · muestras de 30 s de Deezer',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 12)),
            ],
          ),
        );
      },
    );
  }
}

/// Subtítulo gris de sección (sin mayúsculas).
class SectionLabelPlain extends StatelessWidget {
  const SectionLabelPlain(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 12),
        child: Text(text,
            style: TextStyle(fontSize: 17, color: context.palette.textMuted)),
      );
}

class _GenreTile extends StatelessWidget {
  const _GenreTile({
    required this.label,
    required this.gradient,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final LinearGradient gradient;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Género $label',
      // El degradado va en un Container y el toque en un Material
      // transparente encima (antes se usaba Ink, que se pintaba DETRÁS del
      // fondo de la pantalla y por eso las tarjetas se veían sin color).
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 2.5,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(
                child: Text(label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArtistBubble extends StatelessWidget {
  const _ArtistBubble({
    required this.artist,
    required this.favorite,
    required this.onTap,
  });

  final MusicArtist artist;
  final bool favorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkResponse(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: '${artist.name}${favorite ? ', favorito' : ''}',
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: favorite ? p.highlight : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipOval(
                      child: NetworkSquare(
                        url: artist.pictureUrl,
                        seed: artist.name,
                        size: 60,
                        radius: 30,
                        icon: Icons.person,
                      ),
                    ),
                  ),
                  if (favorite)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: p.highlight,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(3),
                        child: const Icon(Icons.favorite,
                            size: 12, color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(artist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}
