import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/routes/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/confirm_dialogs.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../domain/social_entities.dart';
import 'coincidences_page.dart';
import 'ranking_page.dart';
import 'social_controller.dart';
import 'social_widgets.dart';
import 'person_profile_page.dart';
import '../../notifications/inbox_page.dart';
import '../../client/presentation/controllers/chat_controller.dart';
import '../../client/presentation/pages/chat_page.dart';

/// Pestaña Amigos: buscar y agregar personas, solicitudes, lista de amigos,
/// ranking y coincidencias.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<FriendEntry> _results = [];
  bool _searching = false;
  String? _searchError;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    // Después del primer cuadro (no se puede avisar cambios durante build).
    Future.microtask(Injector.socialHub.refreshFriends);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQuery(String text) {
    _debounce?.cancel();
    if (text.trim().length < 2) {
      setState(() {
        _results = [];
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(text));
  }

  Future<void> _search(String text) async {
    setState(() => _searching = true);
    try {
      final r = await Injector.socialHub.search(text.trim());
      if (!mounted || _searchCtrl.text.trim() != text.trim()) return;
      setState(() {
        _results = r;
        _searchError = null;
        _searching = false;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _searchError = e.message;
        _searching = false;
      });
    }
  }

  /// [action] devuelve el mensaje que se muestra al terminar.
  Future<void> _do(String id, Future<String> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyId = id);
    try {
      final done = await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
      if (_searchCtrl.text.trim().length >= 2) await _search(_searchCtrl.text);
    } on SocialActionException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _busyId = null);
  }

  Future<void> _add(FriendEntry f) => _do(f.id, () async {
        final res = await Injector.socialHub.sendRequest(f.id);
        // 'amigos' = la otra persona ya te había enviado solicitud.
        return res == 'amigos'
            ? '¡Ahora tú y ${f.name} son amigos!'
            : 'Solicitud enviada a ${f.name}';
      });

  /// Abre el chat con un amigo.
  Future<void> _message(FriendEntry f) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final match = await Injector.chat
          .friendChat(id: f.id, name: f.name, username: f.username);
      if (!mounted) return;
      AppNav.push(context, ChatPage(match: match));
    } on ChatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _remove(FriendEntry f) async {
    final ok = await showConfirmDialog(
      context,
      title: f.status == 'amigo' ? '¿Quitar a ${f.name}?' : '¿Cancelar la solicitud?',
      message: f.status == 'amigo'
          ? 'Ya no aparecerá en tu ranking ni en tus coincidencias.'
          : 'Podrás enviarla de nuevo cuando quieras.',
      confirmLabel: f.status == 'amigo' ? 'Quitar' : 'Cancelar solicitud',
      cancelLabel: 'Volver',
    );
    if (!ok || !mounted) return;
    await _do(f.id, () async {
      await Injector.socialHub.remove(f.id);
      return f.status == 'amigo' ? '${f.name} ya no está en tus amigos' : 'Solicitud cancelada';
    });
  }

  @override
  Widget build(BuildContext context) {
    final hub = Injector.socialHub;
    final p = context.palette;
    if (!hub.isAvailable) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScreenHeader(title: 'Amigos'),
            Expanded(
              child: EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'Conecta el servidor',
                message:
                    'Amigos, ranking, recompensas y coincidencias necesitan Supabase '
                    'para encontrar a personas reales (ver SUPABASE.md).',
              ),
            ),
          ],
        ),
      );
    }
    return ListenableBuilder(
      listenable: hub,
      builder: (context, _) {
        final incoming = hub.incoming;
        final outgoing = hub.outgoing;
        final friends = [...hub.friends]
          ..sort((a, b) => b.seasonPoints.compareTo(a.seasonPoints));
        return RefreshIndicator(
          onRefresh: hub.refreshFriends,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              ScreenHeader(
                title: 'Amigos',
                subtitle: friends.length == 1 ? '1 amigo' : '${friends.length} amigos',
                trailing: const NotificationBell(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _QuickCard(
                      emoji: '🏆',
                      title: 'Ranking',
                      subtitle: 'Temporada de 12 h',
                      onTap: () => AppNav.push(context, const RankingPage()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickCard(
                      emoji: '🎧',
                      title: 'Coincidencias',
                      subtitle: 'Lo que escuchan igual',
                      onTap: () => AppNav.push(context, const CoincidencesPage()),
                    ),
                  ),
                ],
              ),
              const BlockTitle('Agregar amigos'),
              TextField(
                controller: _searchCtrl,
                onChanged: _onQuery,
                textInputAction: TextInputAction.search,
                onSubmitted: (t) {
                  if (t.trim().length >= 2) _search(t);
                },
                decoration: const InputDecoration(
                  hintText: 'Busca por @usuario o nombre',
                  prefixIcon: Icon(Icons.person_search),
                ),
              ),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_searchError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_searchError!, style: TextStyle(color: p.danger)),
                )
              else if (_searchCtrl.text.trim().length >= 2 && _results.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('No encontramos a nadie con ese nombre.',
                      style: TextStyle(color: p.textMuted)),
                )
              else
                for (final r in _results)
                  _PersonTile(
                    entry: r,
                    busy: _busyId == r.id,
                    trailing: switch (r.status) {
                      'amigo' => Text('Amigos ✓', style: TextStyle(color: p.highlight)),
                      'enviada' => Text('Enviada', style: TextStyle(color: p.textMuted)),
                      'recibida' => SmallGradientButton(
                          label: 'Aceptar', minWidth: 72, onPressed: () => _add(r)),
                      _ => SmallGradientButton(
                          label: 'Agregar', minWidth: 72, onPressed: () => _add(r)),
                    },
                  ),
              if (incoming.isNotEmpty) ...[
                const BlockTitle('Solicitudes recibidas'),
                for (final f in incoming)
                  _PersonTile(
                    entry: f,
                    busy: _busyId == f.id,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Rechazar',
                          icon: Icon(Icons.close, color: p.danger),
                          onPressed: () => _do(f.id, () async {
                            await hub.respond(f.id, accept: false);
                            return 'Solicitud rechazada';
                          }),
                        ),
                        SmallGradientButton(
                          label: 'Aceptar',
                          minWidth: 72,
                          onPressed: () => _do(f.id, () async {
                            await hub.respond(f.id, accept: true);
                            return '¡Ahora tú y ${f.name} son amigos!';
                          }),
                        ),
                      ],
                    ),
                  ),
              ],
              if (outgoing.isNotEmpty) ...[
                const BlockTitle('Solicitudes enviadas'),
                for (final f in outgoing)
                  _PersonTile(
                    entry: f,
                    busy: _busyId == f.id,
                    trailing: TextButton(
                      onPressed: () => _remove(f),
                      child: const Text('Cancelar'),
                    ),
                  ),
              ],
              const BlockTitle('Tus amigos', hint: 'ordenados por puntos de la temporada'),
              if (hub.loadingFriends && friends.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (friends.isEmpty)
                Text('Todavía no tienes amigos. Búscalos arriba por su @usuario.',
                    style: TextStyle(color: p.textMuted))
              else
                for (final f in friends)
                  _PersonTile(
                    entry: f,
                    busy: _busyId == f.id,
                    showPoints: true,
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Opciones',
                      onSelected: (value) =>
                          value == 'mensaje' ? _message(f) : _remove(f),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'mensaje', child: Text('Enviar mensaje')),
                        PopupMenuItem(value: 'quitar', child: Text('Quitar amigo')),
                      ],
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpectrumCard(
      radius: 22,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(subtitle,
              style: TextStyle(color: context.palette.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({
    required this.entry,
    required this.trailing,
    this.busy = false,
    this.showPoints = false,
  });

  void _open(BuildContext context) => AppNav.push(
      context, PersonProfilePage(userId: entry.id, name: entry.name));

  final FriendEntry entry;
  final Widget trailing;
  final bool busy;
  final bool showPoints;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SpectrumCard(
        radius: 22,
        padding: const EdgeInsets.all(12),
        onTap: () => _open(context),
        child: Row(
          children: [
            FramedAvatar(
                userId: entry.id, name: entry.name, frame: entry.frame, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NameWithBadge(name: entry.name, badge: entry.badge),
                  Text('@${entry.username}',
                      style: TextStyle(color: p.textMuted, fontSize: 13)),
                  if (showPoints) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        RankChip(rank: entry.rank, small: true),
                        const SizedBox(width: 8),
                        Text('${Formatters.points(entry.seasonPoints)} pts',
                            style: TextStyle(
                                color: p.highlight, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            busy
                ? const SizedBox(
                    width: 40, height: 40, child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ))
                : trailing,
          ],
        ),
      ),
    );
  }
}
