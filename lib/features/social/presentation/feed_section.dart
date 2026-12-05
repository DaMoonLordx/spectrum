import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialogs.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../../music/presentation/music_search_sheet.dart';
import '../../music/presentation/preview_player.dart';
import '../domain/social_entities.dart';
import 'comments_sheet.dart';
import 'person_profile_page.dart';
import 'report_sheet.dart';
import 'social_controller.dart';
import 'social_widgets.dart';
import '../../../core/routes/app_router.dart';

/// Feed de pensamientos con música: lo que publicas tú y tus amigos.
/// Se muestra debajo de las tarjetas del Inicio.
class FeedSection extends StatefulWidget {
  const FeedSection({super.key});

  @override
  State<FeedSection> createState() => _FeedSectionState();
}

class _FeedSectionState extends State<FeedSection> {
  final _hub = Injector.socialHub;
  final _text = TextEditingController();
  SharedSong? _song;
  List<FeedPost> _posts = [];
  bool _loading = true;
  bool _posting = false;
  String? _error;
  int _seenVersion = -1;

  @override
  void initState() {
    super.initState();
    _hub.addListener(_onHub);
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _hub.removeListener(_onHub);
    _text.dispose();
    super.dispose();
  }

  // Se recarga cuando alguien publica, borra o bloquea.
  void _onHub() {
    if (_hub.feedVersion != _seenVersion && mounted) _load();
  }

  Future<void> _load() async {
    _seenVersion = _hub.feedVersion;
    if (!_hub.isActive) {
      setState(() => _loading = false);
      return;
    }
    try {
      final list = await _hub.feed();
      if (!mounted) return;
      setState(() {
        _posts = list;
        _loading = false;
        _error = null;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _pickSong() async {
    final song = await pickRealSong(context, title: 'Elige una canción');
    if (song != null && mounted) setState(() => _song = song);
  }

  Future<void> _publish() async {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _posting = true);
    try {
      await _hub.createPost(body, _song);
      if (!mounted) return;
      _text.clear();
      setState(() {
        _song = null;
        _posting = false;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() => _posting = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _like(FeedPost post) async {
    // Respuesta inmediata; si falla, se vuelve atrás.
    final index = _posts.indexWhere((x) => x.id == post.id);
    if (index < 0) return;
    setState(() => _posts[index] =
        post.copyWith(liked: !post.liked, likes: post.likes + (post.liked ? -1 : 1)));
    try {
      final r = await _hub.toggleLike(post.id);
      if (!mounted) return;
      final i = _posts.indexWhere((x) => x.id == post.id);
      if (i >= 0) setState(() => _posts[i] = _posts[i].copyWith(liked: r.liked, likes: r.likes));
    } on SocialActionException {
      if (!mounted) return;
      final i = _posts.indexWhere((x) => x.id == post.id);
      if (i >= 0) setState(() => _posts[i] = post);
    }
  }

  void _openComments(FeedPost post) {
    showCommentsSheet(
      context,
      post: post,
      onCountChanged: (n) {
        if (!mounted) return;
        final i = _posts.indexWhere((x) => x.id == post.id);
        if (i >= 0) setState(() => _posts[i] = _posts[i].copyWith(comments: n));
      },
    );
  }

  Future<void> _delete(FeedPost post) async {
    final ok = await showConfirmDialog(
      context,
      title: '¿Borrar publicación?',
      message: 'Dejará de verse para tus amigos.',
      confirmLabel: 'Borrar',
    );
    if (!ok || !mounted) return;
    try {
      await _hub.deletePost(post.id);
    } on SocialActionException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (!_hub.isAvailable) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Feed de tus amigos',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Comparte lo que piensas y la música que lo acompaña.',
            style: TextStyle(color: p.textMuted)),
        const SizedBox(height: 12),
        _composer(p),
        const SizedBox(height: 14),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          SpectrumCard(
            child: Row(
              children: [
                Icon(Icons.cloud_off, color: p.textMuted),
                const SizedBox(width: 10),
                Expanded(child: Text(_error!, style: TextStyle(color: p.textMuted))),
                TextButton(onPressed: _load, child: const Text('Reintentar')),
              ],
            ),
          )
        else if (_posts.isEmpty)
          SpectrumCard(
            child: Text(
              'Aún no hay publicaciones. Sé la primera persona en compartir algo, '
              'o agrega amigos para ver las suyas.',
              style: TextStyle(color: p.textMuted),
            ),
          )
        else
          for (final post in _posts)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PostCard(
                post: post,
                onLike: () => _like(post),
                onComment: () => _openComments(post),
                onDelete: () => _delete(post),
              ),
            ),
      ],
    );
  }

  Widget _composer(SpectrumPalette p) {
    final me = Injector.authController.user;
    return SpectrumCard(
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _text,
            maxLines: 3,
            minLines: 2,
            maxLength: 280,
            decoration: InputDecoration(
              hintText: '¿Qué estás pensando, ${(me?.name ?? '').split(' ').first}?',
              border: InputBorder.none,
              counterText: '',
            ),
          ),
          if (_song != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  SongCover(song: _song!, size: 40, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('${_song!.title} · ${_song!.artist}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  IconButton(
                    tooltip: 'Quitar canción',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _song = null),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              TextButton.icon(
                onPressed: _posting ? null : _pickSong,
                icon: const Icon(Icons.music_note, size: 18),
                label: Text(_song == null ? 'Agregar canción' : 'Cambiar canción'),
              ),
              const Spacer(),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _text,
                builder: (_, v, _) => FilledButton(
                  onPressed: (_posting || v.text.trim().isEmpty) ? null : _publish,
                  child: _posting
                      ? const SizedBox(
                          width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Publicar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard(
      {required this.post,
      required this.onLike,
      required this.onComment,
      required this.onDelete});

  final FeedPost post;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onDelete;

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inSeconds < 90) return 'ahora';
    if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'hace ${d.inHours} h';
    if (d.inDays == 1) return 'ayer';
    if (d.inDays < 7) return 'hace ${d.inDays} días';
    return '${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SpectrumCard(
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: post.mine
                    ? null
                    : () => AppNav.push(
                        context, PersonProfilePage(userId: post.userId, name: post.name)),
                child: FramedAvatar(
                    userId: post.userId, name: post.name, frame: post.frame, size: 40),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NameWithBadge(name: post.mine ? 'Tú' : post.name, badge: post.badge),
                    Text(_ago(post.createdAt),
                        style: TextStyle(color: p.textMuted, fontSize: 12)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Más opciones',
                icon: Icon(Icons.more_horiz, color: p.textMuted),
                onSelected: (v) {
                  if (v == 'delete') {
                    onDelete();
                  } else if (v == 'report') {
                    showReportSheet(context,
                        userId: post.userId, userName: post.name, postId: post.id);
                  } else if (v == 'block') {
                    confirmAndBlock(context, userId: post.userId, userName: post.name);
                  }
                },
                itemBuilder: (_) => [
                  if (post.mine)
                    const PopupMenuItem(value: 'delete', child: Text('Borrar'))
                  else ...const [
                    PopupMenuItem(value: 'report', child: Text('Reportar')),
                    PopupMenuItem(value: 'block', child: Text('Bloquear')),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(post.body, style: const TextStyle(fontSize: 15, height: 1.35)),
          if (post.song != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  SongCover(song: post.song!, size: 48, radius: 12),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(post.song!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(post.song!.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.textMuted, fontSize: 13)),
                      ],
                    ),
                  ),
                  PlayPreviewButton(song: post.song!),
                  OpenInSpotifyButton(song: post.song!, size: 22),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onLike,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    children: [
                      Icon(post.liked ? Icons.favorite : Icons.favorite_border,
                          size: 20, color: post.liked ? p.danger : p.textMuted),
                      const SizedBox(width: 6),
                      Text('${post.likes}', style: TextStyle(color: p.textMuted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onComment,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.mode_comment_outlined, size: 20, color: p.textMuted),
                      const SizedBox(width: 6),
                      Text(post.comments == 0 ? 'Comentar' : '${post.comments}',
                          style: TextStyle(color: p.textMuted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
