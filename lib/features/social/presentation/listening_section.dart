import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../../music/presentation/now_playing_prompt.dart';
import '../../music/presentation/preview_player.dart';
import '../domain/social_entities.dart';
import 'social_controller.dart';

/// "Escuchando ahora" + historial de canciones de una persona.
///
/// Lo ven ella misma, sus amigos y sus conexiones (y solo si no lo apagó).
/// Se actualiza solo cada 20 s mientras la pantalla está abierta.
class ListeningSection extends StatefulWidget {
  const ListeningSection({super.key, required this.userId, this.isMe = false});

  final String userId;

  /// true en tu propio perfil: se muestra "así te ven" y el interruptor de privacidad.
  final bool isMe;

  @override
  State<ListeningSection> createState() => _ListeningSectionState();
}

class _ListeningSectionState extends State<ListeningSection> {
  static const _historyPreview = 8;

  ListeningInfo? _info;
  bool _loaded = false;
  bool _failed = false;
  bool _showAll = false;
  bool _toggling = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.isMe) Injector.lastfm.addListener(_onLocal);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  void _onLocal() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (widget.isMe) Injector.lastfm.removeListener(_onLocal);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    // En tu perfil, también se lee directo de ListenBrainz (no depende del servidor).
    if (widget.isMe && Injector.lastfm.isConnected) Injector.lastfm.refreshLocal();
    try {
      final info = await Injector.socialHub.listeningOf(widget.userId, limit: 30);
      if (!mounted) return;
      setState(() {
        _info = info;
        _loaded = true;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Escuchando (cargar): $e');
      if (!mounted) return;
      setState(() {
        _loaded = true;
        if (_info == null) _failed = true;
      });
    }
  }

  Future<void> _toggleShare(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _toggling = true);
    try {
      await Injector.socialHub.setListeningShare(on);
      await _load();
    } on SocialActionException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  /// Lo que suena ahora: lo del servidor o, en tu perfil, lo leído directo.
  NowPlaying? _effectiveNow(ListeningInfo? info) {
    final server = info?.now;
    if (server != null || !widget.isMe) return server;
    final local = Injector.lastfm.nowPlaying;
    if (local == null) return null;
    final t = DateTime.now();
    return NowPlaying(song: local.song, since: t, updatedAt: t);
  }

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inSeconds < 90) return 'hace un momento';
    if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'hace ${d.inHours} h';
    if (d.inDays == 1) return 'ayer';
    if (d.inDays < 7) return 'hace ${d.inDays} días';
    return '${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (!_loaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
              width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
        ),
      );
    }
    final info = _info;
    // Sin Supabase no hay otras personas ni historial.
    if (info == null && !_failed) return const SizedBox.shrink();
    if (_failed || info == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BlockTitle('Escuchando'),
          Text('No se pudo cargar lo que escucha. Revisa tu conexión.',
              style: TextStyle(color: p.textMuted)),
          if (widget.isMe) ...[
            const SizedBox(height: 10),
            _nowCard(p, _effectiveNow(null)),
          ],
        ],
      );
    }
    if (!info.visible) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BlockTitle('Escuchando'),
          Text(
            info.reason == 'private'
                ? 'Prefiere no mostrar lo que escucha.'
                : 'Agrégale como amigo para ver lo que escucha.',
            style: TextStyle(color: p.textMuted),
          ),
        ],
      );
    }

    final history = info.history;
    final shown = _showAll ? history : history.take(_historyPreview).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BlockTitle(widget.isMe ? 'Así te ven tus amigos' : 'Escuchando ahora'),
        if (widget.isMe) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: info.shared,
            onChanged: _toggling ? null : _toggleShare,
            title: const Text('Mostrar lo que escucho'),
            subtitle: Text(
              'Tus amigos y conexiones verán lo que suena ahora y tu historial. '
              'Al apagarlo desaparece de inmediato.',
              style: TextStyle(color: p.textMuted),
            ),
          ),
          if (!Injector.lastfm.isConnected)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Conecta tu app de música (ListenBrainz) para que aparezca lo que escuchas.',
                style: TextStyle(color: p.textMuted),
              ),
            ),
          if (!info.shared)
            Text('Ahora mismo nadie más ve esto.', style: TextStyle(color: p.textMuted))
          else
            _nowCard(p, _effectiveNow(info)),
        ] else
          _nowCard(p, info.now),
        const BlockTitle('Historial'),
        if (history.isEmpty)
          Text(
            widget.isMe
                ? 'Aún no hay historial. Aparecerá cuando escuches algo con tu app de música conectada.'
                : 'Aún no hay historial de canciones.',
            style: TextStyle(color: p.textMuted),
          )
        else ...[
          for (final e in shown) _HistoryRow(entry: e, ago: _ago(e.at)),
          if (history.length > shown.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _showAll = true),
                child: Text('Ver más (${history.length - shown.length})'),
              ),
            ),
        ],
      ],
    );
  }

  Widget _nowCard(SpectrumPalette p, NowPlaying? now) {
    if (now == null) {
      return SpectrumCard(
        radius: 22,
        child: Row(
          children: [
            Icon(Icons.headphones_outlined, color: p.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: widget.isMe
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No se detecta nada sonando',
                            style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(
                          !Injector.lastfm.deviceSupported
                              ? (Injector.lastfm.isAndroid
                                  ? 'Recuerda conectar Pano Scrobbler para mostrar lo que estás escuchando.'
                                  : 'Conecta tu app de música para mostrar lo que estás escuchando.')
                              : Injector.lastfm.deviceEnabled
                                  ? 'Pon una canción en Spotify u otra app y aparecerá aquí en unos segundos.'
                                  : 'Activa "Device Broadcast Status" en Spotify para mostrar lo que estás escuchando.',
                          style: TextStyle(color: p.textMuted, height: 1.3),
                        ),
                        if (Injector.lastfm.isAndroid && !Injector.lastfm.deviceEnabled)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: GestureDetector(
                              onTap: () => showNowPlayingPrompt(context, force: true),
                              child: Text('Cómo activarlo',
                                  style: TextStyle(
                                      color: p.accent, fontWeight: FontWeight.w700)),
                            ),
                          ),
                      ],
                    )
                  : Text('No está escuchando nada en este momento.',
                      style: TextStyle(color: p.textMuted)),
            ),
          ],
        ),
      );
    }
    return SpectrumCard(
      radius: 22,
      child: Row(
        children: [
          SongCover(song: now.song, size: 58, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(now.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(now.song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _Equalizer(color: p.highlight),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text('Escuchando ahora · ${_ago(now.since)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: p.highlight,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PlayPreviewButton(song: now.song, size: 30),
          OpenInSpotifyButton(song: now.song),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.ago});

  final ListenEntry entry;
  final String ago;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final song = entry.song;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SongCover(song: song, size: 44, radius: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${song.artist} · $ago',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.textMuted, fontSize: 13)),
              ],
            ),
          ),
          PlayPreviewButton(song: song, size: 26),
          OpenInSpotifyButton(song: song, size: 22),
        ],
      ),
    );
  }
}

/// Barritas que se mueven mientras suena la canción.
class _Equalizer extends StatefulWidget {
  const _Equalizer({required this.color});

  final Color color;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 14,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 4,
                height: 4 + 10 * (0.5 + 0.5 * math.sin(_ctrl.value * 2 * math.pi + i * 1.8)),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
