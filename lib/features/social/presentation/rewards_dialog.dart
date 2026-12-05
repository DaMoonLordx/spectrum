import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/social_entities.dart';
import 'social_widgets.dart';

/// Si hay premios nuevos de temporadas terminadas, los muestra una vez.
Future<void> showPendingRewards(BuildContext context) async {
  final rewards = Injector.socialHub.takeUnseenRewards();
  if (rewards.isEmpty || !context.mounted) return;
  final total = rewards.fold<int>(0, (sum, r) => sum + r.coins);
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return AlertDialog(
        backgroundColor: p.surface,
        title: Text('🏆 ¡Ganaste $total monedas!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in rewards)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_line(r)),
              ),
            const SizedBox(height: 6),
            Text('Canjéalas en la Tienda por marcos e insignias.',
                style: TextStyle(color: p.textMuted)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('¡Genial!'),
          ),
        ],
      );
    },
  );
}

String _line(SeasonReward r) {
  final when =
      '${r.endedAt.day.toString().padLeft(2, '0')}/${r.endedAt.month.toString().padLeft(2, '0')} '
      '${r.endedAt.hour.toString().padLeft(2, '0')}:00';
  if (r.participants < 2) {
    return 'Temporada que cerró el $when: +${r.coins} por jugar (ningún amigo jugó)';
  }
  final place = r.position <= 3 ? positionLabel(r.position) : '${r.position}.º';
  return 'Temporada que cerró el $when: $place lugar de '
      '${r.participants} amigos → +${r.coins} monedas';
}
