import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../controllers/discovery_controller.dart';
import '../../../music/presentation/preview_player.dart';
import 'chat_page.dart';

/// Detalle de una persona: lista secundaria con canciones en común.
/// Si no hay canciones se muestra el estado vacío.
class MatchDetailPage extends StatelessWidget {
  const MatchDetailPage({super.key, required this.match});

  final MusicMatch match;

  Future<void> _message(BuildContext context) async {
    final discovery = Injector.discovery;
    final messenger = ScaffoldMessenger.of(context);
    var target = discovery.connectionFor(match.id);
    if (target == null) {
      final result = await discovery.like(match);
      if (!context.mounted) return;
      switch (result) {
        case LikeResult.connected:
          target = discovery.connectionFor(match.id) ?? match;
          messenger.showSnackBar(
            SnackBar(content: Text('¡Te conectaste con ${match.name}!')),
          );
        case LikeResult.pending:
          messenger.showSnackBar(SnackBar(
            content: Text(
                'Le diste Me gusta a ${match.name}. Podrán chatear cuando te lo devuelva.'),
          ));
          return;
        case LikeResult.failed:
          messenger.showSnackBar(const SnackBar(
              content: Text('No se pudo registrar tu Me gusta. Inténtalo de nuevo')));
          return;
      }
    }
    if (!context.mounted) return;
    AppNav.push(context, ChatPage(match: target ?? match));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    const RoundBackButton(),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(match.name,
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  children: [
                    Row(
                      children: [
                        UserAvatar(userId: match.id, name: match.name, size: 72),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(match.title,
                                  style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800)),
                              Text('${match.compatibility}% compatibles',
                                  style: TextStyle(
                                      color: p.highlight,
                                      fontWeight: FontWeight.w700)),
                              if (match.distanceKm > 0)
                                Text('A ${match.distanceKm} km de ti',
                                    style: TextStyle(color: p.textMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(match.bio, style: TextStyle(color: p.textMuted)),
                    const BlockTitle('Gustos en común'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tag in match.sharedTags)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: p.field,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(tag),
                          ),
                      ],
                    ),
                    const BlockTitle('Canciones en común'),
                    if (match.sharedSongs.isEmpty)
                      const EmptyState(
                        icon: Icons.library_music_outlined,
                        title: 'Aún no comparten canciones',
                        message:
                            'Escríbele y descubran qué suena en sus playlists.',
                      )
                    else
                      for (final song in match.sharedSongs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SpectrumCard(
                            radius: 18,
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                SongCover(song: song, size: 44, radius: 12),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(song.title,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      Text(song.artist,
                                          style:
                                              TextStyle(color: p.textMuted)),
                                    ],
                                  ),
                                ),
                                PlayPreviewButton(song: song, size: 28),
                                OpenInSpotifyButton(song: song),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: GradientButton(
                  label: Injector.discovery.isRemote &&
                          !Injector.discovery.isConnected(match.id)
                      ? 'Dar Me gusta'
                      : 'Enviar mensaje',
                  onPressed: () => _message(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
