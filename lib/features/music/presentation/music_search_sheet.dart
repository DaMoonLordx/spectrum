import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../data/music_models.dart';
import 'preview_player.dart';

/// Hoja para buscar y elegir una canción REAL de Spotify.
/// Sin texto muestra [suggested] (por ejemplo tus favoritas) y canciones
/// populares recientes.
Future<SharedSong?> pickRealSong(
  BuildContext context, {
  String title = 'Buscar canción',
  List<SharedSong> exclude = const [],
  List<SharedSong> suggested = const [],
}) async {
  final song = await showModalBottomSheet<SharedSong>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SearchSheet<SharedSong>(
      title: title,
      hint: 'Canción o artista',
      emptyLoader: () async {
        final top = await Injector.music.trendingTracks(limit: 20);
        return [
          ...suggested,
          ...top.where((s) => !suggested.contains(s)),
        ];
      },
      emptyLabel: suggested.isEmpty ? 'Populares en Spotify' : 'Tus favoritas y populares',
      search: (q) => Injector.music.searchTracks(q),
      isDisabled: exclude.contains,
      itemBuilder: (ctx, s, disabled) => ListTile(
        enabled: !disabled,
        leading: SongCover(song: s, size: 46, radius: 10),
        title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(disabled ? '${s.artist} · ya está en tu lista' : s.artist,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: PlayPreviewButton(song: s, size: 28),
        onTap: disabled ? null : () => Navigator.of(ctx).pop(s),
      ),
    ),
  );
  // Al cerrar la hoja se detiene la muestra que estuviera sonando.
  await Injector.player.stop();
  return song;
}

/// Hoja para buscar y elegir un artista REAL de Spotify.
Future<MusicArtist?> pickRealArtist(
  BuildContext context, {
  List<String> exclude = const [],
}) {
  final lower = exclude.map((e) => e.toLowerCase()).toSet();
  return showModalBottomSheet<MusicArtist>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SearchSheet<MusicArtist>(
      title: 'Añadir artista',
      hint: 'Nombre del artista',
      emptyLoader: () async {
        // Primero tus más escuchados (si conectaste tu app de música) y luego
        // artistas populares, para que nunca empiece vacío.
        final names = await Injector.lastfm.topArtistNames(limit: 6);
        final mine = <MusicArtist>[];
        final found = await Future.wait([
          for (final n in names)
            Injector.music
                .searchArtists(n, limit: 1)
                .catchError((Object _) => <MusicArtist>[]),
        ]);
        for (final l in found) {
          if (l.isNotEmpty && !mine.any((a) => a.id == l.first.id)) mine.add(l.first);
        }
        final popular = await Injector.music.trendingArtists(limit: 20);
        return [...mine, ...popular.where((a) => !mine.any((m) => m.id == a.id))];
      },
      emptyLabel: 'Sugerencias para ti',
      search: (q) => Injector.music.searchArtists(q),
      isDisabled: (a) => lower.contains(a.name.toLowerCase()),
      itemBuilder: (ctx, a, disabled) => ListTile(
        enabled: !disabled,
        leading: ClipOval(
          child: NetworkSquare(
              url: a.pictureUrl, seed: a.name, size: 46, radius: 23, icon: Icons.person),
        ),
        title: Text(a.name),
        subtitle: disabled ? const Text('Ya está en tus favoritos') : null,
        onTap: disabled ? null : () => Navigator.of(ctx).pop(a),
      ),
    ),
  );
}

class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({
    required this.title,
    required this.hint,
    required this.emptyLoader,
    required this.emptyLabel,
    required this.search,
    required this.isDisabled,
    required this.itemBuilder,
  });

  final String title;
  final String hint;
  final Future<List<T>> Function() emptyLoader;
  final String emptyLabel;
  final Future<List<T>> Function(String query) search;
  final bool Function(T item) isDisabled;
  final Widget Function(BuildContext context, T item, bool disabled) itemBuilder;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<T> _items = [];
  bool _loading = true;
  String? _error;
  int _request = 0; // para ignorar respuestas viejas

  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _load(text));
  }

  Future<void> _load(String text) async {
    final id = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = text.trim();
      final items = q.isEmpty ? await widget.emptyLoader() : await widget.search(q);
      if (!mounted || id != _request) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on MusicApiException catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Búsqueda de música: $e');
      if (!mounted || id != _request) return;
      setState(() {
        _error = 'No se pudieron cargar los resultados. Inténtalo de nuevo';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mq = MediaQuery.of(context);
    final searching = _ctrl.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: mq.size.height * 0.8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
                child: Text(widget.title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _ctrl,
                  autofocus: false,
                  textInputAction: TextInputAction.search,
                  onChanged: _onChanged,
                  onSubmitted: _load,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 4),
                child: Text(searching ? 'Resultados en Spotify' : widget.emptyLabel,
                    style: TextStyle(color: p.textMuted)),
              ),
              Expanded(child: _body(p)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(SpectrumPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off, color: p.textMuted, size: 40),
              const SizedBox(height: 10),
              Text(error, textAlign: TextAlign.center),
              TextButton(onPressed: () => _load(_ctrl.text), child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text('Sin resultados. Prueba con otro nombre.',
            style: TextStyle(color: p.textMuted)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: _items.length,
      itemBuilder: (ctx, i) {
        final item = _items[i];
        return widget.itemBuilder(ctx, item, widget.isDisabled(item));
      },
    );
  }
}
