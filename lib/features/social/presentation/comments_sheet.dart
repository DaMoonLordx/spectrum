import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialogs.dart';
import '../domain/social_entities.dart';
import 'report_sheet.dart';
import 'social_controller.dart';
import 'social_widgets.dart';

/// Hoja con los comentarios de una publicación y el campo para comentar.
/// [onCountChanged] avisa cuántos comentarios hay para actualizar el feed.
Future<void> showCommentsSheet(
  BuildContext context, {
  required FeedPost post,
  required ValueChanged<int> onCountChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _CommentsSheet(post: post, onCountChanged: onCountChanged),
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.post, required this.onCountChanged});

  final FeedPost post;
  final ValueChanged<int> onCountChanged;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _hub = Injector.socialHub;
  final _text = TextEditingController();
  List<PostComment> _items = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _hub.comments(widget.post.id);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _error = null;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      final count = await _hub.addComment(widget.post.id, body);
      widget.onCountChanged(count);
      _text.clear();
      await _load();
      if (mounted) setState(() => _sending = false);
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete(PostComment c) async {
    final ok = await showConfirmDialog(
      context,
      title: '¿Borrar comentario?',
      message: 'Dejará de verse en la publicación.',
      confirmLabel: 'Borrar',
    );
    if (!ok || !mounted) return;
    try {
      await _hub.deleteComment(c.id);
      if (!mounted) return;
      setState(() => _items = _items.where((x) => x.id != c.id).toList());
      widget.onCountChanged(_items.length);
    } on SocialActionException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inSeconds < 90) return 'ahora';
    if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'hace ${d.inHours} h';
    if (d.inDays == 1) return 'ayer';
    return 'hace ${d.inDays} días';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final height = MediaQuery.of(context).size.height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            const SizedBox(height: 14),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: p.textMuted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 12),
            Text('Comentarios',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(widget.post.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 13)),
            ),
            const Divider(height: 20),
            Expanded(child: _list(p)),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        maxLength: 200,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Escribe un comentario…',
                          counterText: '',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (_, v, _) => IconButton(
                        tooltip: 'Enviar',
                        onPressed: (_sending || v.text.trim().isEmpty) ? null : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : Icon(Icons.send_rounded, color: p.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(SpectrumPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TextStyle(color: p.textMuted)),
            TextButton(onPressed: _load, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text('Aún no hay comentarios. ¡Escribe el primero!',
            style: TextStyle(color: p.textMuted)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, i) {
        final c = _items[i];
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FramedAvatar(userId: c.userId, name: c.name, frame: c.frame, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: NameWithBadge(name: c.mine ? 'Tú' : c.name, badge: c.badge)),
                      const SizedBox(width: 8),
                      Text(_ago(c.createdAt),
                          style: TextStyle(color: p.textMuted, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(c.body, style: const TextStyle(height: 1.3)),
                ],
              ),
            ),
            if (c.canDelete || !c.mine)
              PopupMenuButton<String>(
                tooltip: 'Más opciones',
                icon: Icon(Icons.more_horiz, color: p.textMuted, size: 20),
                onSelected: (v) {
                  if (v == 'delete') {
                    _delete(c);
                  } else if (v == 'report') {
                    showReportSheet(context,
                        userId: c.userId,
                        userName: c.name,
                        postId: widget.post.id,
                        commentId: c.id);
                  } else if (v == 'block') {
                    confirmAndBlock(context,
                        userId: c.userId,
                        userName: c.name,
                        onBlocked: _load);
                  }
                },
                itemBuilder: (_) => [
                  if (c.canDelete) const PopupMenuItem(value: 'delete', child: Text('Borrar')),
                  if (!c.mine) ...const [
                    PopupMenuItem(value: 'report', child: Text('Reportar')),
                    PopupMenuItem(value: 'block', child: Text('Bloquear')),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}
