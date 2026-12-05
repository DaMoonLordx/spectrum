import 'package:flutter/material.dart';

import '../di/injector.dart';
import '../theme/app_theme.dart';

/// Avatar circular: la foto de perfil si la persona tiene una (se pasa su
/// [userId]) y, si no, la inicial del nombre.
/// Cada nombre tiene su propio degradado; `useAccent` usa el color de acento
/// (para el avatar de la persona que tiene la sesión abierta).
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.size = 48,
    this.useAccent = false,
    this.userId,
  });

  final String name;
  final double size;
  final bool useAccent;

  /// Id de la persona: con él se busca su foto de perfil.
  final String? userId;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    final gradient =
        useAccent ? context.palette.gradient : AppColors.gradientFor(trimmed);
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: gradient),
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final id = userId;
    if (id == null || id.isEmpty || !Injector.avatars.isAvailable) return initial;

    return ListenableBuilder(
      listenable: Injector.avatars,
      builder: (context, _) {
        final url = Injector.avatars.urlFor(id);
        if (url == null) return initial;
        return ClipOval(
          child: SizedBox(
            width: size,
            height: size,
            child: Image.network(
              url,
              key: ValueKey(url),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : initial,
              errorBuilder: (_, _, _) {
                // Sin foto: se recuerda y se muestra la inicial.
                WidgetsBinding.instance
                    .addPostFrameCallback((_) => Injector.avatars.markMissing(id));
                return initial;
              },
            ),
          ),
        );
      },
    );
  }
}
