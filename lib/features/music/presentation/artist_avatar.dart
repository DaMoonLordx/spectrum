import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../data/music_models.dart';
import 'preview_player.dart';

/// Foto real de un artista (de Spotify), buscada por su nombre.
/// Las fotos se guardan en memoria para no repetir búsquedas.
class ArtistAvatar extends StatelessWidget {
  const ArtistAvatar({super.key, required this.name, this.size = 64, this.openOnTap = true});

  final String name;
  final double size;

  /// Al tocar la foto se abre el artista en Spotify.
  final bool openOnTap;

  static final Map<String, Future<MusicArtist?>> _cache = {};

  static Future<MusicArtist?> _lookup(String name) =>
      _cache.putIfAbsent(name.toLowerCase(), () async {
        try {
          final found = await Injector.music.searchArtists(name, limit: 5);
          if (found.isEmpty) return null;
          final exact = found.where((a) => a.name.toLowerCase() == name.toLowerCase());
          return exact.isNotEmpty ? exact.first : found.first;
        } on MusicApiException {
          _cache.remove(name.toLowerCase()); // se reintenta la próxima vez
          return null;
        }
      });

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final artist = await _lookup(name);
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(spotifyArtistLink(name, id: artist?.id)),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      messenger?.showSnackBar(const SnackBar(content: Text('No se pudo abrir Spotify')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MusicArtist?>(
      future: _lookup(name),
      builder: (context, snap) {
        final avatar = ClipOval(
          child: NetworkSquare(
            url: snap.data?.pictureUrl,
            seed: name,
            size: size,
            radius: size / 2,
            icon: Icons.person,
          ),
        );
        if (!openOnTap) return avatar;
        return GestureDetector(
          onTap: () => _open(context),
          child: Tooltip(message: 'Abrir a $name en Spotify', child: avatar),
        );
      },
    );
  }
}

/// Foto + nombre de un artista, con una acción opcional (por ejemplo ✕).
class ArtistTile extends StatelessWidget {
  const ArtistTile({
    super.key,
    required this.name,
    this.size = 64,
    this.onTap,
    this.badgeIcon,
  });

  final String name;
  final double size;
  final VoidCallback? onTap;

  /// Iconito sobre la foto (por ejemplo Icons.close para quitar).
  final IconData? badgeIcon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkResponse(
      onTap: onTap,
      radius: size * 0.7,
      child: SizedBox(
        width: size + 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ArtistAvatar(name: name, size: size, openOnTap: onTap == null),
                if (badgeIcon != null)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: p.danger, shape: BoxShape.circle),
                      child: Icon(badgeIcon, size: 13, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Fila horizontal con las fotos de varios artistas.
class ArtistRow extends StatelessWidget {
  const ArtistRow({super.key, required this.names, this.size = 64});

  final List<String> names;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final n in names)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ArtistTile(name: n, size: size),
            ),
        ],
      ),
    );
  }
}
