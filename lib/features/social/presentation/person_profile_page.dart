import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_background.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/single_choice_chips.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../../music/presentation/artist_avatar.dart';
import '../../music/presentation/favorite_actions.dart';
import '../../music/presentation/preview_player.dart';
import '../domain/social_entities.dart';
import 'listening_section.dart';
import 'report_sheet.dart';
import 'social_controller.dart';
import 'social_widgets.dart';
import '../../../core/routes/app_router.dart';
import '../../client/presentation/controllers/chat_controller.dart';
import '../../client/presentation/pages/chat_page.dart';

/// Perfil de un amigo o una conexión: su música favorita, lo que escucha
/// últimamente, sus artistas más escuchados, su rango y su compatibilidad.
class PersonProfilePage extends StatefulWidget {
  const PersonProfilePage({super.key, required this.userId, required this.name});

  final String userId;

  /// Se muestra mientras carga.
  final String name;

  @override
  State<PersonProfilePage> createState() => _PersonProfilePageState();
}

class _PersonProfilePageState extends State<PersonProfilePage> {
  PersonProfile? _person;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    Future.microtask(Injector.player.stop);
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      final person = await Injector.socialHub.personProfile(widget.userId);
      if (!mounted) return;
      setState(() {
        _person = person;
        _error = null;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _friendAction(PersonProfile person) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      if (person.friendStatus == 'recibida') {
        await Injector.socialHub.respond(person.id, accept: true);
        messenger.showSnackBar(
            SnackBar(content: Text('¡Ahora tú y ${person.name} son amigos!')));
      } else {
        final res = await Injector.socialHub.sendRequest(person.id);
        messenger.showSnackBar(SnackBar(
            content: Text(res == 'amigos'
                ? '¡Ahora tú y ${person.name} son amigos!'
                : 'Solicitud enviada a ${person.name}')));
      }
      await _fetch();
    } on SocialActionException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final person = _person;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _fetch,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Row(
                  children: [
                    const RoundBackButton(),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(person?.name ?? widget.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                    ),
                    if (widget.userId != Injector.authController.user?.id)
                      IconButton(
                        tooltip: 'Reportar o bloquear',
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => showPersonMenu(
                          context,
                          userId: widget.userId,
                          userName: person?.name ?? widget.name,
                          onBlocked: () {
                            if (mounted) Navigator.of(context).pop();
                          },
                        ),
                      ),
                  ],
                ),
                if (_error != null)
                  SizedBox(
                    height: 400,
                    child: EmptyState(
                      icon: Icons.person_off_outlined,
                      title: 'No se pudo abrir el perfil',
                      message: _error!,
                      actionLabel: 'Reintentar',
                      onAction: _fetch,
                    ),
                  )
                else if (person == null)
                  const Padding(
                    padding: EdgeInsets.all(60),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  ..._content(context, person),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, PersonProfile person) {
    final p = context.palette;
    final details = [
      if (person.age != null) '${person.age} años',
      if (person.city.isNotEmpty) person.city,
    ].join(' · ');
    return [
      const SizedBox(height: 18),
      Center(child: FramedAvatar(
          userId: person.id, name: person.name, frame: person.frame, size: 104)),
      const SizedBox(height: 12),
      Center(
        child: NameWithBadge(
          name: person.name,
          badge: person.badge,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ),
      Center(
        child: Text('@${person.username}${details.isEmpty ? '' : ' · $details'}',
            style: TextStyle(color: p.textMuted)),
      ),
      const SizedBox(height: 10),
      Center(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            RankChip(rank: person.rank),
            if (!person.isMe)
              _Pill(text: '${person.compatibility}% compatibles', color: p.highlight),
            _Pill(
                text: '${Formatters.points(person.seasonPoints)} pts esta temporada',
                color: p.textMuted),
          ],
        ),
      ),
      if (!person.isMe) ...[
        const SizedBox(height: 16),
        _friendButton(person),
      ],
      if (person.bio.isNotEmpty) ...[
        const SizedBox(height: 16),
        SpectrumCard(radius: 22, child: Text(person.bio)),
      ],

      // ---- Lo que escucha: ahora mismo + historial
      ListeningSection(userId: person.id, isMe: person.isMe),
      if (person.topArtists.isNotEmpty) ...[
        const BlockTitle('Artistas que más escucha'),
        ArtistRow(names: person.topArtists),
      ],

      // ---- Favoritos del perfil
      const BlockTitle('Artistas favoritos'),
      person.artists.isEmpty
          ? Text('Sin artistas favoritos.', style: TextStyle(color: p.textMuted))
          : ArtistRow(names: person.artists),
      const BlockTitle('Canciones favoritas'),
      if (person.songs.isEmpty)
        Text('Sin canciones favoritas.', style: TextStyle(color: p.textMuted))
      else
        for (final s in person.songs) _SongRow(song: s),
      if (person.genres.isNotEmpty) ...[
        const BlockTitle('Géneros'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in person.genres)
              PillChip(
                label: g,
                selected: Injector.profile.profile.genres.contains(g),
                onTap: null,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text('Resaltados: los que también te gustan a ti.',
            style: TextStyle(color: p.textMuted, fontSize: 12)),
      ],
    ];
  }

  bool _openingChat = false;

  /// Abre el chat con este amigo (lo crea si no existía).
  Future<void> _openChat(PersonProfile person) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _openingChat = true);
    try {
      final match = await Injector.chat.friendChat(
          id: person.id, name: person.name, username: person.username);
      if (!mounted) return;
      AppNav.push(context, ChatPage(match: match));
    } on ChatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  Widget _friendButton(PersonProfile person) {
    final p = context.palette;
    switch (person.friendStatus) {
      case 'amigo':
        return Column(
          children: [
            Text('✓ Son amigos',
                style: TextStyle(color: p.highlight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            GradientButton(
              label: 'Enviar mensaje',
              isLoading: _openingChat,
              onPressed: _openingChat ? null : () => _openChat(person),
            ),
          ],
        );
      case 'enviada':
        return Center(
          child: Text('Solicitud enviada', style: TextStyle(color: p.textMuted)),
        );
      default:
        return GradientButton(
          label: person.friendStatus == 'recibida' ? 'Aceptar solicitud de amistad' : 'Agregar como amigo',
          isLoading: _busy,
          onPressed: _busy ? null : () => _friendAction(person),
        );
    }
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: context.palette.field,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
      );
}

class _SongRow extends StatelessWidget {
  const _SongRow({required this.song});

  final SharedSong song;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: Injector.profile,
      builder: (context, _) {
        final mine = Injector.profile.profile.songs.contains(song);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SongCover(song: song, size: 46, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textMuted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: mine ? 'Quitar de favoritas' : 'Añadir a mis favoritas',
                icon: Icon(mine ? Icons.favorite : Icons.favorite_border, color: p.highlight),
                onPressed: () => toggleFavoriteSong(context, song),
              ),
              PlayPreviewButton(song: song, size: 28),
              OpenInSpotifyButton(song: song, size: 22),
            ],
          ),
        );
      },
    );
  }
}
