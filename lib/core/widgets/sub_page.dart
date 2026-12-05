import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'gradient_background.dart';
import 'screen_header.dart';

/// Pantalla secundaria con botón ← y título (Ajustes, Editar perfil...).
/// `bottom` queda fijo abajo (botón de guardar) y el contenido hace scroll.
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.child,
    this.bottom,
    this.onBack,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? bottom;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: [
                    RoundBackButton(onPressed: onBack),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  child: child,
                ),
              ),
              if (bottom != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: bottom,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Texto auxiliar gris bajo un campo.
class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key, this.size = 14});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(color: context.palette.textMuted, fontSize: size));
}
