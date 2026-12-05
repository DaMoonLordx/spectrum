import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/setting_tiles.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../settings/presentation/widgets/language_picker.dart';
import '../../../music/presentation/artist_avatar.dart';
import '../../../music/presentation/preview_player.dart';
import '../../../social/domain/social_entities.dart';
import '../../../social/presentation/social_widgets.dart';
import '../../../music/presentation/music_connect_page.dart';
import '../../../../core/routes/app_router.dart';
import '../../../social/presentation/listening_section.dart';

/// Pestaña Perfil del cliente (mockup "Valeria Montes, 21").
class ClientProfilePage extends StatelessWidget {
  const ClientProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: Listenable.merge([
        Injector.authController,
        Injector.profile,
        Injector.userSettings,
        Injector.socialHub,
        Injector.games,
        Injector.lastfm,
      ]),
      builder: (context, _) {
        final user = Injector.authController.user;
        final profile = Injector.profile.profile;
        final name = user?.name ?? '';
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Ajustes',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.settings),
              ),
            ),
            Center(
              child: FramedAvatar(
                  userId: user?.id,
                  name: name,
                  frame: Injector.socialHub.status?.frame,
                  size: 112,
                  useAccent: true),
            ),
            const SizedBox(height: 16),
            Text(
                '$name, ${profile.age}'
                '${Injector.socialHub.status?.badge != null ? ' ${Injector.socialHub.status!.badge}' : ''}',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Center(
              child: Wrap(
                spacing: 8,
                children: [
                  RankChip(
                      rank: PlayerRank.forPoints(
                          Injector.socialHub.status?.totalPoints ??
                              Injector.games.localTotalPoints)),
                  if (Injector.socialHub.status != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.field,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('🪙 ${Injector.socialHub.status!.coins}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              profile.bio.isEmpty ? 'Añade una descripción en Editar perfil.' : profile.bio,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted),
            ),
            const SizedBox(height: 18),
            Text('Géneros favoritos', style: TextStyle(color: p.textMuted)),
            const SizedBox(height: 10),
            profile.genres.isEmpty
                ? Text('Aún no elegiste géneros.',
                    style: TextStyle(color: p.textMuted))
                : Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final g in profile.genres)
                      PillChip(label: g, selected: true, onTap: null),
                  ]),
            const SizedBox(height: 16),
            Text('Artistas favoritos', style: TextStyle(color: p.textMuted)),
            const SizedBox(height: 10),
            profile.artists.isEmpty
                ? Text('Aún no elegiste artistas.',
                    style: TextStyle(color: p.textMuted))
                : ArtistRow(names: profile.artists),
            if (profile.songs.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Canciones favoritas', style: TextStyle(color: p.textMuted)),
              const SizedBox(height: 10),
              for (final s in profile.songs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SongCover(song: s, size: 44, radius: 12),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(s.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: p.textMuted)),
                          ],
                        ),
                      ),
                      PlayPreviewButton(song: s, size: 28),
                      OpenInSpotifyButton(song: s, size: 22),
                    ],
                  ),
                ),
            ],
            // Lo que escucho: ahora mismo + historial (como lo ven mis amigos).
            if (user != null && Injector.lastfm.canShare)
              ListeningSection(userId: user.id, isMe: true),
            const SizedBox(height: 22),
            GradientButton(
              label: 'Editar perfil',
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.editProfile),
            ),
            const SizedBox(height: 14),
            SettingTile(
              title: '🎧 Tu app de música',
              subtitle: Injector.lastfm.isConnected
                  ? 'Conectada con ListenBrainz (${Injector.lastfm.username})'
                  : 'Conecta Spotify, YouTube Music, Apple Music…',
              onTap: () => AppNav.push(context, const MusicConnectPage()),
            ),
            const SizedBox(height: 10),
            SettingTile(
              title: 'Notificaciones',
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.notifications),
            ),
            const SizedBox(height: 10),
            SettingTile(
              title: 'Privacidad',
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.privacy),
            ),
            const SizedBox(height: 10),
            SettingTile(
              title:
                  'Idioma: ${languageLabel(Injector.userSettings.account.language)}',
              onTap: () => pickLanguage(context),
            ),
            const SizedBox(height: 14),
            OutlinedPillButton(
              label: 'Cerrar sesión',
              color: p.danger,
              onPressed: () => confirmAndSignOut(context),
            ),
          ],
        );
      },
    );
  }
}
