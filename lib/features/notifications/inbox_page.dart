import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/routes/app_router.dart';
import '../../core/routes/app_routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/spectrum_card.dart';
import '../../core/widgets/sub_page.dart';
import '../client/presentation/pages/chat_page.dart';
import '../social/presentation/person_profile_page.dart';
import '../social/presentation/ranking_page.dart';
import 'notifications_controller.dart';

/// Campanita con el número de notificaciones sin leer.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final n = Injector.notifications;
    final p = context.palette;
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) {
        final count = n.unread;
        return IconButton(
          tooltip: count == 0 ? 'Notificaciones' : '$count notificaciones sin leer',
          onPressed: () => AppNav.push(context, const InboxPage()),
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text(count > 9 ? '9+' : '$count'),
            backgroundColor: p.danger,
            child: const Icon(Icons.notifications_outlined, size: 28),
          ),
        );
      },
    );
  }
}

/// Bandeja de notificaciones: mensajes, solicitudes, conexiones, ranking…
class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  @override
  void initState() {
    super.initState();
    // Después del primer cuadro: estas llamadas avisan cambios a otras pantallas.
    Future.microtask(() async {
      await Injector.notifications.refresh();
      await Injector.notifications.markAllRead();
    });
  }

  static (IconData, String) _look(String kind) => switch (kind) {
        'mensaje' => (Icons.chat_bubble, 'Mensaje'),
        'solicitud' => (Icons.person_add_alt_1, 'Solicitud'),
        'amistad' => (Icons.people, 'Amistad'),
        'conexion' => (Icons.favorite, 'Conexión'),
        'me_gusta' => (Icons.thumb_up, 'Me gusta'),
        'ranking' => (Icons.emoji_events, 'Ranking'),
        _ => (Icons.notifications, 'Aviso'),
      };

  void _open(AppNotification n) {
    switch (n.kind) {
      case 'mensaje':
        final match = Injector.discovery.chats
            .where((m) => m.conversationId == n.conversationId || m.id == n.fromId)
            .firstOrNull;
        if (match != null) {
          AppNav.push(context, ChatPage(match: match));
          return;
        }
      case 'ranking':
        AppNav.push(context, const RankingPage());
        return;
      case 'me_gusta':
        Navigator.of(context).maybePop();
        return;
    }
    final from = n.fromId;
    if (from != null) {
      AppNav.push(context, PersonProfilePage(userId: from, name: n.title));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ctrl = Injector.notifications;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final items = ctrl.items;
        return SubPage(
          title: 'Notificaciones',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!ctrl.isRemote)
                const SizedBox(
                  height: 360,
                  child: EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Conecta el servidor',
                    message: 'Las notificaciones de mensajes, amigos y ranking '
                        'necesitan Supabase. El recordatorio de racha sí funciona.',
                  ),
                )
              else if (items.isEmpty)
                const SizedBox(
                  height: 360,
                  child: EmptyState(
                    icon: Icons.notifications_none,
                    title: 'Sin notificaciones',
                    message: 'Aquí verás mensajes, solicitudes de amistad, '
                        'conexiones nuevas y cuando alguien te supere en el ranking.',
                  ),
                )
              else
                for (final n in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SpectrumCard(
                      radius: 22,
                      padding: const EdgeInsets.all(14),
                      color: n.read ? null : p.accent.withAlpha(35),
                      onTap: () => _open(n),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: p.field,
                            child: Icon(_look(n.kind).$1, color: p.highlight, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(n.title,
                                    style: const TextStyle(fontWeight: FontWeight.w800)),
                                if (n.body.isNotEmpty)
                                  Text(n.body,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: p.textMuted)),
                                const SizedBox(height: 4),
                                Text(
                                    '${_look(n.kind).$2} · ${Formatters.timeAgo(n.createdAt)}',
                                    style: TextStyle(color: p.textMuted, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.notifications),
                  icon: const Icon(Icons.tune),
                  label: const Text('Elegir qué notificaciones recibir'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
