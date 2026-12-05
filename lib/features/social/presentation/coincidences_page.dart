import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_background.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../../music/presentation/preview_player.dart';
import '../../music/presentation/music_connect_page.dart';
import '../../../core/routes/app_router.dart';
import '../domain/social_entities.dart';
import 'person_profile_page.dart';
import 'social_controller.dart';

/// Coincidencias con tus amigos: canciones que los dos escucharon (con ▶ en
/// la app) o guardaron como favoritas, y artistas que los dos escuchan.
class CoincidencesPage extends StatefulWidget {
  const CoincidencesPage({super.key});

  @override
  State<CoincidencesPage> createState() => _CoincidencesPageState();
}

class _CoincidencesPageState extends State<CoincidencesPage> {
  List<Coincidence> _items = [];
  bool _loading = true;
  String? _error;
  String _filter = 'todo'; // todo | canciones | artistas

  @override
  void initState() {
    super.initState();
    // Después del primer cuadro: la sincronización avisa cambios a otras
    // pantallas y eso no se puede hacer mientras se construye esta.
    Future.microtask(_fetch); // _loading ya empieza en true
  }

  @override
  void dispose() {
    Future.microtask(Injector.player.stop);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _fetch();
  }

  Future<void> _fetch() async {
    // Primero se trae lo último que escuchaste en tu app de música.
    final lf = Injector.lastfm;
    final last = lf.lastSync;
    if (lf.isConnected &&
        (last == null || DateTime.now().difference(last) > const Duration(minutes: 5))) {
      await lf.sync();
    }
    try {
      final items = await Injector.socialHub.coincidences();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Misma canción: se agrupa por canción para mostrar a todos los amigos.
    final bySong = <String, List<Coincidence>>{};
    final songOf = <String, SharedSong>{};
    for (final c in _items.where((c) => c.isSameSong && c.song != null)) {
      final key = c.song!.key;
      songOf[key] = c.song!;
      (bySong[key] ??= []).add(c);
    }
    // Mismo artista: se agrupa por artista.
    final byArtist = <String, List<Coincidence>>{};
    for (final c in _items.where((c) => !c.isSameSong)) {
      (byArtist[c.artist] ??= []).add(c);
    }

    // Más amigos primero y, a igualdad, lo más reciente.
    DateTime latest(List<Coincidence> l) => l
        .map((c) => c.at ?? DateTime.fromMillisecondsSinceEpoch(0))
        .reduce((a, b) => a.isAfter(b) ? a : b);
    int byPopularity(List<Coincidence> a, List<Coincidence> b) {
      final n = b.length.compareTo(a.length);
      return n != 0 ? n : latest(b).compareTo(latest(a));
    }

    final songGroups = bySong.entries.toList()..sort((x, y) => byPopularity(x.value, y.value));
    final artistGroups = byArtist.entries.toList()
      ..sort((x, y) => byPopularity(x.value, y.value));

    // Sintonía por amigo: una canción en común pesa más que un artista.
    final tune = <String, _Tune>{};
    for (final c in _items) {
      final t = tune[c.friendId] ??= _Tune(c.friendId, c.friendName);
      if (c.isSameSong) {
        t.songs++;
      } else {
        t.artists++;
      }
    }
    final ranking = tune.values.toList()..sort((a, b) => b.score.compareTo(a.score));
    final maxScore = ranking.isEmpty ? 1 : ranking.first.score;

    final showSongs = _filter != 'artistas';
    final showArtists = _filter != 'canciones';

    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                const Row(
                  children: [
                    RoundBackButton(),
                    SizedBox(width: 16),
                    Expanded(
                      child: Text('Coincidencias',
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Lo que tú y tus amigos escucharon en los últimos 30 días (en su app '
                  'de música conectada o con ▶ aquí) o guardaron como favorito.',
                  style: TextStyle(color: p.textMuted),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  SizedBox(
                    height: 300,
                    child: EmptyState(
                      icon: Icons.cloud_off,
                      title: 'No se pudieron cargar',
                      message: _error!,
                      actionLabel: 'Reintentar',
                      onAction: _load,
                    ),
                  )
                else if (_items.isEmpty)
                  SizedBox(
                    height: 340,
                    child: EmptyState(
                      icon: Icons.graphic_eq,
                      title: 'Aún no hay coincidencias',
                      message: Injector.lastfm.isConnected
                          ? 'Agrega amigos y pídeles que conecten su app de música. '
                              'Cuando escuchen lo mismo o al mismo artista, aparecerá aquí.'
                          : 'Conecta tu app de música (Spotify, YouTube Music…) para '
                              'comparar lo que escuchas con tus amigos.',
                      actionLabel:
                          Injector.lastfm.isConnected ? null : 'Conectar mi app de música',
                      onAction: Injector.lastfm.isConnected
                          ? null
                          : () async {
                              await AppNav.push(context, const MusicConnectPage());
                              if (mounted) _load();
                            },
                    ),
                  )
                else ...[
                  const SizedBox(height: 14),
                  Text(
                    '${songGroups.length} ${songGroups.length == 1 ? 'canción' : 'canciones'} y '
                    '${artistGroups.length} ${artistGroups.length == 1 ? 'artista' : 'artistas'} '
                    'en común con ${ranking.length} ${ranking.length == 1 ? 'amigo' : 'amigos'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const BlockTitle('Tu mejor sintonía'),
                  for (final t in ranking.take(5))
                    _TuneRow(tune: t, ratio: t.score / maxScore),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final f in const [
                        ('todo', 'Todo'),
                        ('canciones', 'Canciones'),
                        ('artistas', 'Artistas'),
                      ])
                        ChoiceChip(
                          label: Text(f.$2),
                          selected: _filter == f.$1,
                          onSelected: (_) => setState(() => _filter = f.$1),
                        ),
                    ],
                  ),
                  if (showSongs && songGroups.isNotEmpty) ...[
                    const BlockTitle('Escucharon lo mismo que tú'),
                    for (final e in songGroups)
                      _SongCard(song: songOf[e.key]!, friends: e.value, when: latest(e.value)),
                  ],
                  if (showArtists && artistGroups.isNotEmpty) ...[
                    const BlockTitle('Algo parecido: mismo artista'),
                    for (final e in artistGroups) _ArtistCard(artist: e.key, items: e.value),
                  ],
                  if ((!showSongs || songGroups.isEmpty) && (!showArtists || artistGroups.isEmpty))
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Center(
                        child: Text('Nada en esta categoría todavía.',
                            style: TextStyle(color: p.textMuted)),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Puntos de sintonía de un amigo contigo.
class _Tune {
  _Tune(this.id, this.name);
  final String id;
  final String name;
  int songs = 0;
  int artists = 0;
  int get score => songs * 3 + artists;
}

String _agoText(DateTime at) {
  if (at.millisecondsSinceEpoch == 0) return '';
  final d = DateTime.now().difference(at);
  if (d.inHours < 24) return 'hoy';
  if (d.inDays == 1) return 'ayer';
  if (d.inDays < 30) return 'hace ${d.inDays} días';
  return '';
}

class _TuneRow extends StatelessWidget {
  const _TuneRow({required this.tune, required this.ratio});

  final _Tune tune;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final parts = [
      if (tune.songs > 0) '${tune.songs} ${tune.songs == 1 ? 'canción' : 'canciones'}',
      if (tune.artists > 0) '${tune.artists} ${tune.artists == 1 ? 'artista' : 'artistas'}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SpectrumCard(
        radius: 20,
        padding: const EdgeInsets.all(12),
        onTap: () => AppNav.push(context, PersonProfilePage(userId: tune.id, name: tune.name)),
        child: Row(
          children: [
            UserAvatar(userId: tune.id, name: tune.name, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tune.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(parts.join(' · '), style: TextStyle(color: p.textMuted, fontSize: 13)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio.clamp(0.05, 1.0),
                      minHeight: 6,
                      backgroundColor: p.field,
                      color: p.accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SongCard extends StatelessWidget {
  const _SongCard({required this.song, required this.friends, required this.when});

  final SharedSong song;
  final List<Coincidence> friends;
  final DateTime when;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final names = friends.map((f) => f.friendName.split(' ').first).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SpectrumCard(
        radius: 22,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SongCover(song: song, size: 54),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(song.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textMuted)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final f in friends.take(4))
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: GestureDetector(
                            onTap: () => AppNav.push(context,
                                PersonProfilePage(userId: f.friendId, name: f.friendName)),
                            child: UserAvatar(userId: f.friendId, name: f.friendName, size: 24),
                          ),
                        ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                            _agoText(when).isEmpty ? 'También: $names' : 'También: $names · ${_agoText(when)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.highlight, fontSize: 13)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PlayPreviewButton(song: song),
            OpenInSpotifyButton(song: song, size: 22),
          ],
        ),
      ),
    );
  }
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({required this.artist, required this.items});

  final String artist;
  final List<Coincidence> items;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SpectrumCard(
        radius: 22,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => openSpotifyLink(context, spotifyArtistLink(artist)),
              child: Row(
                children: [
                  Flexible(
                    child: Text('🎤 $artist',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.open_in_new, size: 16, color: p.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 6),
            for (final c in items)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    UserAvatar(userId: c.friendId, name: c.friendName, size: 26),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.friendSong != null
                            ? '${c.friendName.split(' ').first} escuchó "${c.friendSong!.title}"'
                            : '${c.friendName.split(' ').first} también lo tiene de favorito',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textMuted),
                      ),
                    ),
                    if (c.friendSong != null) PlayPreviewButton(song: c.friendSong!, size: 26),
                    if (c.friendSong != null) OpenInSpotifyButton(song: c.friendSong!, size: 22),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
