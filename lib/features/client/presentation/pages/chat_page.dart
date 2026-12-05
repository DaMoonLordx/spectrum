import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../domain/entities/client_entities.dart';
import '../../../music/presentation/music_search_sheet.dart';
import '../../../music/presentation/preview_player.dart';
import '../../../social/presentation/person_profile_page.dart';

/// Conversación con una conexión. Los mensajes se guardan por cuenta.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.match});

  final MusicMatch match;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _inputCtrl = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    Injector.chat.openConversation(widget.match);
  }

  @override
  void dispose() {
    Injector.chat.leaveConversation();
    // Se detiene la muestra al salir (fuera del desmontaje del árbol).
    Future.microtask(Injector.player.stop);
    _inputCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _warnNotSent() {
    if (!mounted) return;
    final why = Injector.chat.lastSendError;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(why == null
              ? 'No se pudo enviar el mensaje. Inténtalo de nuevo'
              : 'No se pudo enviar: $why')),
    );
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    final ok = await Injector.chat.send(widget.match, text);
    if (!ok) {
      if (mounted) _inputCtrl.text = text; // no se pierde lo que escribió
      _warnNotSent();
    }
  }

  Future<void> _pickSong() async {
    final song = await pickRealSong(
      context,
      title: 'Compartir una canción',
      suggested: Injector.profile.profile.songs,
    );
    if (song == null || !mounted) return;
    final ok = await Injector.chat.sendSong(widget.match, song);
    if (!ok) _warnNotSent();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final match = widget.match;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: SpectrumCard(
                  radius: 26,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  // Tocar el encabezado abre su perfil con su música.
                  onTap: Injector.socialHub.isActive
                      ? () => AppNav.push(context,
                          PersonProfilePage(userId: match.id, name: match.name))
                      : null,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Volver',
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      UserAvatar(userId: match.id, name: match.name, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(match.name,
                                style: const TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.w800)),
                            Text(
                                Injector.discovery.isRemote
                                    ? (match.username != null
                                        ? '@${match.username} · ver perfil'
                                        : 'Ver perfil')
                                    : 'En línea',
                                style: TextStyle(color: p.highlight)),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Opciones',
                        onSelected: (value) async {
                          if (value != 'delete') return;
                          final done = await confirmDeleteConversation(context, match);
                          if (done && context.mounted) {
                            Navigator.of(context).maybePop();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'delete', child: Text('Eliminar conversación')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: Injector.chat,
                  builder: (context, _) {
                    final messages = Injector.chat.messages(match.id);
                    _toEnd();
                    return ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      itemCount: messages.length,
                      itemBuilder: (_, i) => _Bubble(message: messages[i]),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    Material(
                      color: p.surface,
                      shape: CircleBorder(side: BorderSide(color: p.border)),
                      child: IconButton(
                        tooltip: 'Compartir canción',
                        icon: Icon(Icons.music_note, color: p.highlight),
                        onPressed: _pickSong,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _inputCtrl,
                        maxLength: 500,
                        textInputAction: TextInputAction.send,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Escribe un mensaje',
                          counterText: '',
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 18, vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: Colors.transparent,
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: p.gradient,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: _send,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 15),
                            child: Text('Enviar',
                                style: TextStyle(
                                    color: p.onAccent,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mine = message.fromMe;
    final maxWidth = MediaQuery.of(context).size.width * 0.78;
    final song = message.song;

    Widget content;
    if (song != null) {
      content = Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine ? null : p.surface,
          gradient: mine ? p.gradient : null,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SongCover(song: song, size: 50),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.title,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: mine ? p.onAccent : p.text)),
                  Text(song.artist,
                      style: TextStyle(
                          color: mine ? p.onAccent.withAlpha(200) : p.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 4),
            PlayPreviewButton(
                song: song, color: mine ? p.onAccent : p.highlight),
            OpenInSpotifyButton(
                song: song, color: mine ? p.onAccent : p.textMuted),
          ],
        ),
      );
    } else {
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: mine ? null : p.field,
          gradient: mine ? p.gradient : null,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(message.text,
            style: TextStyle(
                fontSize: 16, color: mine ? p.onAccent : p.text)),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: content,
        ),
      ),
    );
  }
}


/// Pregunta y elimina la conversación (solo para quien la elimina).
/// Devuelve true si se eliminó.
Future<bool> confirmDeleteConversation(BuildContext context, MusicMatch match) async {
  final p = context.palette;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('¿Eliminar conversación?'),
      content: Text(
          'Se borrará solo para ti. ${match.name} seguirá viendo sus mensajes.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('Eliminar', style: TextStyle(color: p.danger)),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  final done = await Injector.chat.deleteConversation(match);
  if (!context.mounted) return done;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(done
        ? 'Conversación eliminada'
        : 'No se pudo eliminar la conversación. Inténtalo de nuevo'),
  ));
  return done;
}
