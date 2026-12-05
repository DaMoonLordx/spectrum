import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/setting_tiles.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../domain/settings_models.dart';

/// Notificaciones: categorías + horario de "No molestar". Se guardan por cuenta.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  Future<void> _pickDnd(BuildContext context, NotificationSettings n) async {
    final from = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: n.dndFromMinutes ~/ 60, minute: n.dndFromMinutes % 60),
      helpText: 'No molestar desde',
    );
    if (from == null || !context.mounted) return;
    final to = await showTimePicker(
      context: context,
      initialTime:
          TimeOfDay(hour: n.dndToMinutes ~/ 60, minute: n.dndToMinutes % 60),
      helpText: 'No molestar hasta',
    );
    if (to == null) return;
    Injector.userSettings.updateNotifications(n.copyWith(
      dndFromMinutes: from.hour * 60 + from.minute,
      dndToMinutes: to.hour * 60 + to.minute,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final controller = Injector.userSettings;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final n = controller.notifications;
        void update(NotificationSettings v) =>
            controller.updateNotifications(v);
        return SubPage(
          title: 'Notificaciones',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Actividad social'),
              SwitchTile(
                title: 'Nuevas conexiones',
                subtitle: 'Cuando alguien conecta contigo',
                value: n.newConnections,
                onChanged: (v) => update(n.copyWith(newConnections: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Mensajes',
                subtitle: 'Chats de tus conexiones',
                value: n.messages,
                onChanged: (v) => update(n.copyWith(messages: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Solicitudes de amistad',
                subtitle: 'Cuando alguien te agrega o acepta',
                value: n.friendRequests,
                onChanged: (v) => update(n.copyWith(friendRequests: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Me gusta nuevos',
                subtitle: 'Personas interesadas en ti',
                value: n.newLikes,
                onChanged: (v) => update(n.copyWith(newLikes: v)),
              ),
              const SectionLabel('Música y juegos'),
              SwitchTile(
                title: 'Recordatorio de racha',
                subtitle: 'A las 7:00 p. m. si aún no juegas ese día',
                value: n.streakReminder,
                onChanged: (v) => update(n.copyWith(streakReminder: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Ranking',
                subtitle: 'Cuando un amigo te supera en la temporada',
                value: n.ranking,
                onChanged: (v) => update(n.copyWith(ranking: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Retos de minijuegos',
                subtitle: 'Invitaciones a partidas',
                value: n.gameChallenges,
                onChanged: (v) => update(n.copyWith(gameChallenges: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Novedades musicales',
                subtitle: 'Artistas de tus géneros',
                value: n.musicNews,
                onChanged: (v) => update(n.copyWith(musicNews: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Resumen semanal',
                subtitle: 'Tu actividad y récords',
                value: n.weeklySummary,
                onChanged: (v) => update(n.copyWith(weeklySummary: v)),
              ),
              const SectionLabel('Horario'),
              SwitchTile(
                title: 'No molestar',
                subtitle:
                    '${Formatters.minutesToClock(n.dndFromMinutes)} – ${Formatters.minutesToClock(n.dndToMinutes)}',
                value: n.doNotDisturb,
                onChanged: (v) => update(n.copyWith(doNotDisturb: v)),
                onTap: () => _pickDnd(context, n),
              ),
              const SizedBox(height: 6),
              const MutedText('Toca la fila para cambiar el horario.', size: 13),
            ],
          ),
        );
      },
    );
  }
}
