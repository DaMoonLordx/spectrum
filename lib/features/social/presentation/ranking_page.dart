import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_background.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/single_choice_chips.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../domain/social_entities.dart';
import 'social_controller.dart';
import 'social_widgets.dart';
import '../../../core/routes/app_router.dart';
import 'person_profile_page.dart';

/// Ranking de la temporada (12 h) entre amigos o entre conexiones.
class RankingPage extends StatefulWidget {
  const RankingPage({super.key, this.scope = 'amigos'});

  /// 'amigos' o 'conexiones'.
  final String scope;

  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  late String _scope = widget.scope;
  List<LeaderboardEntry> _rows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch(); // _loading ya empieza en true
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final rows = await Injector.socialHub.leaderboard(_scope);
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _seasonEnded() async {
    await Injector.socialHub.claimRewards();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = Injector.socialHub.status;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    const RoundBackButton(),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text('Ranking',
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                        colors: [Color(0xFF4C1D95), Color(0xFF9D174D)]),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('La temporada termina en',
                          style: TextStyle(color: Colors.white70)),
                      if (status != null)
                        SeasonCountdown(
                          endsAt: status.seasonEndsAt,
                          onFinished: _seasonEnded,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w900),
                        ),
                      const SizedBox(height: 6),
                      const Text(
                        'Cada 12 horas gana quien tenga más puntos entre sus amigos:\n'
                        '🥇 100 monedas · 🥈 60 · 🥉 30 · por jugar 10',
                        style: TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    PillChip(
                      label: 'Amigos',
                      selected: _scope == 'amigos',
                      onTap: () {
                        setState(() => _scope = 'amigos');
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    PillChip(
                      label: 'Conexiones',
                      selected: _scope == 'conexiones',
                      onTap: () {
                        setState(() => _scope = 'conexiones');
                        _load();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  SizedBox(
                    height: 300,
                    child: EmptyState(
                      icon: Icons.cloud_off,
                      title: 'No se pudo cargar el ranking',
                      message: _error!,
                      actionLabel: 'Reintentar',
                      onAction: _load,
                    ),
                  )
                else if (_rows.length <= 1)
                  SizedBox(
                    height: 300,
                    child: EmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: _scope == 'amigos'
                          ? 'Agrega amigos para competir'
                          : 'Aún no tienes conexiones',
                      message: _scope == 'amigos'
                          ? 'En la pestaña Amigos busca a alguien por su @usuario.'
                          : 'Da "Me gusta" en Inicio para conectar con personas.',
                    ),
                  )
                else
                  for (final r in _rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SpectrumCard(
                        radius: 22,
                        padding: const EdgeInsets.all(12),
                        color: r.isMe ? p.accent.withAlpha(45) : null,
                        onTap: () => AppNav.push(context,
                            PersonProfilePage(userId: r.id, name: r.name)),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 34,
                              child: Text(positionLabel(r.position),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 20, fontWeight: FontWeight.w900)),
                            ),
                            const SizedBox(width: 8),
                            FramedAvatar(
                                userId: r.id, name: r.name, frame: r.frame, size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  NameWithBadge(
                                      name: r.isMe ? '${r.name} (tú)' : r.name,
                                      badge: r.badge),
                                  const SizedBox(height: 4),
                                  RankChip(rank: r.rank, small: true),
                                ],
                              ),
                            ),
                            Text('${Formatters.points(r.seasonPoints)} pts',
                                style: TextStyle(
                                    color: p.highlight,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16)),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
