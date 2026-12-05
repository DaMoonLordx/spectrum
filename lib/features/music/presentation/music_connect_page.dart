import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../../../core/widgets/sub_page.dart';
import '../data/listenbrainz_api.dart';
import '../../social/presentation/listening_section.dart';
import 'now_playing_prompt.dart';
import 'preview_player.dart';

/// "Conecta tu app de música": cada persona conecta su cuenta de ListenBrainz,
/// que recibe lo que escucha en Spotify, YouTube Music, Apple Music, Deezer…
/// Con eso Spectrum compara lo que realmente escuchas con tus amigos.
class MusicConnectPage extends StatefulWidget {
  const MusicConnectPage({super.key});

  @override
  State<MusicConnectPage> createState() => _MusicConnectPageState();
}

class _MusicConnectPageState extends State<MusicConnectPage> {
  final _userCtrl = TextEditingController();

  @override
  void dispose() {
    _userCtrl.dispose();
    super.dispose();
  }

  Future<void> _open(BuildContext context, Uri url) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text('No se pudo abrir $url')));
    }
  }

  Future<void> _connect(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await Injector.lastfm.connect(_userCtrl.text);
    if (ok) {
      messenger.showSnackBar(SnackBar(
          content: Text('¡Conectado como ${Injector.lastfm.username}! Ya se sincronizó lo que escuchas')));
      if (context.mounted) await showNowPlayingPrompt(context);
    }
  }

  Future<void> _import(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final r = await Injector.lastfm.importFavorites();
    if (r == null) {
      // El motivo ya se muestra en la tarjeta; se avisa también aquí.
      messenger.showSnackBar(SnackBar(
          content: Text(Injector.lastfm.error ?? 'No se pudo leer lo que escuchas')));
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text(r.isEmpty
          ? 'Todavía no hay escuchas tuyas en ListenBrainz. Conecta tu Spotify allá, '
              'escucha algo y vuelve a intentarlo.'
          : 'Listo: agregamos ${r.songs} '
              '${r.songs == 1 ? 'canción' : 'canciones'} y ${r.artists} '
              '${r.artists == 1 ? 'artista' : 'artistas'} a tu perfil'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final lf = Injector.lastfm;
    final p = context.palette;
    return ListenableBuilder(
      listenable: lf,
      builder: (context, _) {
        final last = lf.lastSync;
        return SubPage(
          title: 'Tu app de música',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Conecta lo que escuchas en Spotify, YouTube Music, Apple Music, Deezer u '
                'otra app. Spectrum lo usa para tu compatibilidad, para ver coincidencias '
                'con tus amigos y para llenar tu perfil.',
                style: TextStyle(color: p.textMuted),
              ),
              const SizedBox(height: 16),
              if (lf.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(lf.error!, style: TextStyle(color: p.danger)),
                ),
              if (lf.isConnected) ...[
                SpectrumCard(
                  radius: 22,
                  child: Row(
                    children: [
                      const Text('🎧', style: TextStyle(fontSize: 34)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Conectado como ${lf.username}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 17)),
                            Text(
                              last == null
                                  ? 'Aún sin sincronizar'
                                  : 'Sincronizado a las '
                                      '${last.hour.toString().padLeft(2, '0')}:'
                                      '${last.minute.toString().padLeft(2, '0')}',
                              style: TextStyle(color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                      if (lf.isBusy)
                        const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: 'Sincronizar ahora',
                  isLoading: lf.isBusy,
                  onPressed: lf.isBusy ? null : lf.sync,
                ),
                const SizedBox(height: 10),
                OutlinedPillButton(
                  label: 'Llenar mi perfil con lo que más escucho',
                  onPressed: lf.isBusy ? null : () => _import(context),
                ),
                if (lf.canShare && lf.userId != null)
                  ListeningSection(userId: lf.userId!, isMe: true)
                else ...[
                const BlockTitle('Escuchado recientemente'),
                if (lf.recent.isEmpty)
                  Text(
                    'Aún no hay canciones. Si acabas de conectar tu app, escucha algo y '
                    'pulsa "Sincronizar ahora".',
                    style: TextStyle(color: p.textMuted),
                  )
                else
                  for (final s in lf.recent.take(15))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SongCover(song: s.song, size: 44, radius: 10),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.song.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  s.nowPlaying ? '${s.song.artist} · sonando ahora' : s.song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: s.nowPlaying ? p.highlight : p.textMuted),
                                ),
                              ],
                            ),
                          ),
                          PlayPreviewButton(song: s.song, size: 28),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 18),
                TextButton(
                  onPressed: lf.isBusy ? null : lf.disconnect,
                  child: Text('Desconectar ListenBrainz', style: TextStyle(color: p.danger)),
                ),
              ] else ...[
                const BlockTitle('Cómo funciona'),
                const _Step(
                  n: '1',
                  title: 'Crea tu cuenta gratis de ListenBrainz',
                  text: 'ListenBrainz guarda lo que escuchas en cualquier app ("scrobbles"). '
                      'Es abierto, gratuito y sin publicidad. Su cuenta es una cuenta de '
                      'MusicBrainz: se crea en musicbrainz.org/register.',
                ),
                const _Step(
                  n: '2',
                  title: 'Conecta tu app de música a ListenBrainz',
                  text: 'Spotify: en listenbrainz.org → Configuración → Conectar servicios → '
                      'Spotify.\n'
                      'YouTube Music, Apple Music, Deezer u otras: en Android instala un '
                      '"scrobbler" gratuito (por ejemplo Pano Scrobbler) y elige ListenBrainz. '
                      'Si ya usabas Last.fm, ListenBrainz puede importar tu historial.',
                ),
                const _Step(
                  n: '3',
                  title: 'Escribe tu usuario aquí',
                  text: 'Tu historial de escuchas debe ser público (lo es por defecto).',
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _userCtrl,
                  enabled: !lf.isBusy,
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _connect(context),
                  decoration: const InputDecoration(labelText: 'Usuario de ListenBrainz'),
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: 'Conectar con ListenBrainz',
                  isLoading: lf.isBusy,
                  onPressed: lf.isBusy ? null : () => _connect(context),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => _open(context, Uri.parse(ListenBrainzApi.joinUrl)),
                      child: const Text('Crear cuenta (MusicBrainz)'),
                    ),
                    TextButton(
                      onPressed: () => _open(context, Uri.parse(ListenBrainzApi.profileUrl)),
                      child: const Text('Conectar Spotify'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.title, required this.text});

  final String n;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: p.accent,
            child: Text(n,
                style: TextStyle(color: p.onAccent, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(text, style: TextStyle(color: p.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
