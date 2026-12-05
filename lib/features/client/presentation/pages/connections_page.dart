import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../../core/utils/formatters.dart';
import '../../../social/domain/social_entities.dart';
import '../../../social/presentation/ranking_page.dart';
import '../../../social/presentation/social_controller.dart';
import 'chat_page.dart';

/// Pestaña Chats: personas con conexión mutua.
class ConnectionsPage extends StatelessWidget {
  const ConnectionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: Listenable.merge([Injector.discovery, Injector.chat]),
      builder: (context, _) {
        final people = Injector.discovery.chats;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: 'Chats',
                subtitle: people.length == 1
                    ? '1 conversación'
                    : '${people.length} conversaciones',
              ),
              const SizedBox(height: 14),
              if (people.isNotEmpty && Injector.socialHub.isActive)
                _TopConnectionsBanner(count: people.length),
              Expanded(
                child: people.isEmpty
                    ? const EmptyState(
                        icon: Icons.forum_outlined,
                        title: 'Aún no tienes chats',
                        message:
                            'Conecta con alguien en Inicio o escríbele a un amigo desde su perfil.',
                      )
                    : RefreshIndicator(
                        onRefresh: Injector.discovery.refreshConnections,
                        child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: people.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (_, i) {
                          final m = people[i];
                          final last = Injector.chat.lastMessage(m.id);
                          final lastSong = last?.song ?? (last == null ? m.lastSong : null);
                          final lastText = last?.text ?? m.lastText;
                          final preview = (last == null &&
                                  m.lastText == null &&
                                  m.lastSong == null)
                              ? null
                              : (lastSong != null
                                  ? '♪ ${lastSong.title}'
                                  : lastText);
                          return SpectrumCard(
                            radius: 26,
                            padding: const EdgeInsets.all(14),
                            onTap: () =>
                                AppNav.push(context, ChatPage(match: m)),
                            child: Row(
                              children: [
                                UserAvatar(userId: m.id, name: m.name, size: 62),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text.rich(TextSpan(
                                        text: m.name,
                                        style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800),
                                        children: [
                                          TextSpan(
                                            text: '  ${m.compatibility}%',
                                            style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w400,
                                                color: p.highlight),
                                          ),
                                        ],
                                      )),
                                      const SizedBox(height: 2),
                                      Text(
                                        m.sharedTags.isEmpty
                                            ? (m.username != null
                                                ? '@${m.username}'
                                                : '')
                                            : 'Compartes: ${m.sharedTags.take(2).join(' · ')}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: p.textMuted),
                                      ),
                                      if (preview != null)
                                        Text(
                                          preview,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: m.unread > 0
                                                  ? FontWeight.w800
                                                  : FontWeight.w400),
                                        ),
                                      if (m.unread > 0)
                                        Text(
                                          m.unread == 1
                                              ? '1 mensaje nuevo'
                                              : '${m.unread} mensajes nuevos',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: p.highlight,
                                              fontWeight: FontWeight.w700),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SmallGradientButton(
                                  label: 'Chat',
                                  minWidth: 64,
                                  onPressed: () => AppNav.push(
                                      context, ChatPage(match: m)),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Opciones',
                                  onSelected: (value) {
                                    if (value == 'delete') {
                                      confirmDeleteConversation(context, m);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Eliminar conversación')),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "Quién tiene más puntos entre tus conexiones" en esta temporada.
class _TopConnectionsBanner extends StatefulWidget {
  const _TopConnectionsBanner({required this.count});

  /// Cuántas conexiones hay (si cambia, se vuelve a pedir el ranking).
  final int count;

  @override
  State<_TopConnectionsBanner> createState() => _TopConnectionsBannerState();
}

class _TopConnectionsBannerState extends State<_TopConnectionsBanner> {
  late Future<List<LeaderboardEntry>> _future = _fetch();

  Future<List<LeaderboardEntry>> _fetch() async {
    try {
      return await Injector.socialHub.leaderboard('conexiones');
    } on SocialActionException {
      return const [];
    }
  }

  @override
  void didUpdateWidget(_TopConnectionsBanner old) {
    super.didUpdateWidget(old);
    if (old.count != widget.count) _future = _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FutureBuilder<List<LeaderboardEntry>>(
      future: _future,
      builder: (context, snap) {
        final rows = snap.data ?? const <LeaderboardEntry>[];
        if (rows.isEmpty) return const SizedBox.shrink();
        final top = rows.first;
        final me = rows.where((r) => r.isMe).firstOrNull;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SpectrumCard(
            radius: 22,
            padding: const EdgeInsets.all(14),
            onTap: () async {
              await AppNav.push(context, const RankingPage(scope: 'conexiones'));
              if (mounted) setState(() => _future = _fetch());
            },
            child: Row(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 30)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        top.seasonPoints == 0
                            ? 'Nadie ha jugado esta temporada'
                            : '${top.isMe ? 'Tú vas' : '${top.name.split(' ').first} va'} '
                                'en 1.er lugar con ${Formatters.points(top.seasonPoints)} pts',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (me != null)
                        Text('Tu lugar entre tus conexiones: ${me.position}.º',
                            style: TextStyle(color: p.textMuted, fontSize: 13)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: p.textMuted),
              ],
            ),
          ),
        );
      },
    );
  }
}
