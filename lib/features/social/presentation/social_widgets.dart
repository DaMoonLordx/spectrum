import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/user_avatar.dart';
import '../domain/social_entities.dart';

/// Avatar con el marco de la tienda (si la persona tiene uno puesto).
class FramedAvatar extends StatelessWidget {
  const FramedAvatar({
    super.key,
    required this.name,
    this.frame,
    this.size = 48,
    this.useAccent = false,
    this.userId,
  });

  final String name;

  /// Id de la persona (para mostrar su foto de perfil).
  final String? userId;

  /// Color "#RRGGBB" del marco o null.
  final String? frame;
  final double size;
  final bool useAccent;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(frame);
    final avatar =
        UserAvatar(name: name, size: size, useAccent: useAccent, userId: userId);
    if (color == null) return avatar;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 3),
        boxShadow: [BoxShadow(color: color.withAlpha(110), blurRadius: 10)],
      ),
      child: avatar,
    );
  }
}

/// Nombre + insignia de la tienda (emoji) en una línea.
class NameWithBadge extends StatelessWidget {
  const NameWithBadge({super.key, required this.name, this.badge, this.style});

  final String name;
  final String? badge;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final b = badge;
    return Text(
      b == null ? name : '$name $b',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style ?? const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
    );
  }
}

/// Píldora con el rango (🥉 Bronce, 🥈 Plata…).
class RankChip extends StatelessWidget {
  const RankChip({super.key, required this.rank, this.small = false});

  final PlayerRank rank;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 8 : 12, vertical: small ? 2 : 5),
      decoration: BoxDecoration(
        color: rank.color.withAlpha(45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: rank.color.withAlpha(150)),
      ),
      child: Text('${rank.emoji} ${rank.label}',
          style: TextStyle(
              fontSize: small ? 11 : 13,
              fontWeight: FontWeight.w700,
              color: context.palette.text)),
    );
  }
}

/// Cuenta regresiva hasta que termina la temporada. Al llegar a cero llama
/// a [onFinished] (para entregar premios y empezar la siguiente).
class SeasonCountdown extends StatefulWidget {
  const SeasonCountdown({super.key, required this.endsAt, this.onFinished, this.style});

  final DateTime endsAt;
  final VoidCallback? onFinished;
  final TextStyle? style;

  @override
  State<SeasonCountdown> createState() => _SeasonCountdownState();
}

class _SeasonCountdownState extends State<SeasonCountdown> {
  Timer? _timer;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_fired && !DateTime.now().isBefore(widget.endsAt)) {
        _fired = true;
        widget.onFinished?.call();
      }
    });
  }

  @override
  void didUpdateWidget(SeasonCountdown old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt) _fired = false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = widget.endsAt.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final text =
        '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Text(text, style: widget.style);
  }
}

/// Medalla de la posición (1, 2, 3) o el número.
String positionLabel(int position) => switch (position) {
      1 => '🥇',
      2 => '🥈',
      3 => '🥉',
      _ => '$position',
    };
