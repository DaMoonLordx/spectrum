import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../domain/entities/client_entities.dart';
import '../../../social/domain/social_entities.dart';
import '../../../social/presentation/ranking_page.dart';
import '../../../social/presentation/rewards_dialog.dart';
import '../../../social/presentation/shop_page.dart';
import '../../../social/presentation/social_widgets.dart';
import 'game_play_page.dart';
import '../../../notifications/inbox_page.dart';

/// Minijuegos: rango, puntos de la temporada (12 h), monedas, racha y las
/// tres partidas disponibles.
class GamesPage extends StatefulWidget {
  const GamesPage({super.key});

  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  bool _showingRewards = false;

  void _maybeShowRewards() {
    if (_showingRewards || !Injector.socialHub.hasUnseenRewards) return;
    _showingRewards = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await showPendingRewards(context);
      _showingRewards = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final games = Injector.games;
    final hub = Injector.socialHub;
    final p = context.palette;
    return ListenableBuilder(
      listenable: Listenable.merge([games, hub]),
      builder: (context, _) {
        final streak = games.streak;
        _maybeShowRewards();
        final status = hub.status;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            const ScreenHeader(
              title: 'Minijuegos',
              subtitle: 'Juega, suma puntos y conoce gente nueva.',
              trailing: NotificationBell(),
            ),
            const SizedBox(height: 18),
            _SeasonCard(
              status: status,
              localTotal: games.localTotalPoints,
              streak: streak,
              online: hub.isActive,
              onSeasonEnd: hub.claimRewards,
            ),
            const SizedBox(height: 16),
            _DailyMode(type: _modeOfTheDay()),
            const SizedBox(height: 16),
            Text('Todos los modos (${GameType.values.length})',
                style: TextStyle(color: p.textMuted, fontSize: 16)),
            const SizedBox(height: 10),
            for (final type in GameType.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SpectrumCard(
                  radius: 26,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: AppColors
                              .avatarGradients[type.index %
                                  AppColors.avatarGradients.length],
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: _gameIcon(type),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(type.title,
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(type.tagline,
                                style: TextStyle(color: p.textMuted)),
                            const SizedBox(height: 4),
                            Text(
                                'Récord: ${Formatters.points(games.bestOf(type))} pts',
                                style: TextStyle(color: p.highlight)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SmallGradientButton(
                        label: 'Jugar',
                        minWidth: 72,
                        onPressed: () =>
                            AppNav.push(context, GamePlayPage(type: type)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _gameIcon(GameType type) => Text(type.icon,
      style: const TextStyle(
          color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900));

  /// Un modo distinto cada día (igual para todos).
  GameType _modeOfTheDay() {
    final now = DateTime.now();
    final day = now.difference(DateTime(now.year)).inDays;
    return GameType.values[day % GameType.values.length];
  }
}

/// Tarjeta destacada con el modo del día.
class _DailyMode extends StatelessWidget {
  const _DailyMode({required this.type});

  final GameType type;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SpectrumCard(
      radius: 26,
      padding: const EdgeInsets.all(16),
      onTap: () => AppNav.push(context, GamePlayPage(type: type)),
      child: Row(
        children: [
          Text(type.icon, style: const TextStyle(fontSize: 40)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Modo del día',
                    style: TextStyle(color: p.highlight, fontWeight: FontWeight.w800)),
                Text(type.title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                Text(type.tagline, style: TextStyle(color: p.textMuted)),
              ],
            ),
          ),
          Icon(Icons.play_circle_fill, color: p.highlight, size: 40),
        ],
      ),
    );
  }
}

/// Tarjeta de arriba: rango, puntos de la temporada, cuenta regresiva,
/// monedas y accesos al ranking y a la tienda.
class _SeasonCard extends StatelessWidget {
  const _SeasonCard({
    required this.status,
    required this.localTotal,
    required this.streak,
    required this.online,
    required this.onSeasonEnd,
  });

  final GameStatus? status;
  final int localTotal;
  final int streak;
  final bool online;
  final VoidCallback onSeasonEnd;

  @override
  Widget build(BuildContext context) {
    final s = status;
    final total = s?.totalPoints ?? localTotal;
    final rank = PlayerRank.forPoints(total);
    final next = rank.next;
    const white = TextStyle(color: Colors.white);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFF9D174D)]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(rank.emoji, style: const TextStyle(fontSize: 34)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rango ${rank.label}',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                    Text(
                      next == null
                          ? '${Formatters.points(total)} pts · ¡rango máximo!'
                          : '${Formatters.points(total)} pts · faltan '
                              '${Formatters.points(next.minPoints - total)} para ${next.emoji} ${next.label}',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A0613),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(streak == 1 ? '🔥 1 día' : '🔥 $streak días',
                    style: const TextStyle(color: AppColors.cyan)),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ((total - rank.minPoints) / (next.minPoints - rank.minPoints))
                    .clamp(0.0, 1.0),
                minHeight: 7,
                color: rank.color,
                backgroundColor: Colors.white24,
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (s != null) ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Temporada (12 h)', style: TextStyle(color: Colors.white70)),
                      Text('${Formatters.points(s.seasonPoints)} pts',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Termina en', style: TextStyle(color: Colors.white70)),
                    SeasonCountdown(
                      endsAt: s.seasonEndsAt,
                      onFinished: onSeasonEnd,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('🪙 ${s.coins} monedas', style: white),
                const Spacer(),
                _ChipButton(
                  label: '🏆 Ranking',
                  onTap: () => AppNav.push(context, const RankingPage()),
                ),
                const SizedBox(width: 8),
                _ChipButton(
                  label: '🛍️ Tienda',
                  onTap: () => AppNav.push(context, const ShopPage()),
                ),
              ],
            ),
          ] else
            Text(
              online
                  ? 'Cargando tu temporada…'
                  : 'Con Supabase tus puntos compiten cada 12 h contra tus amigos y ganas monedas.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
        ],
      ),
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x33FFFFFF),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(label,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}
