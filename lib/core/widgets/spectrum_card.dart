import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Tarjeta base de la app: fondo `surface`, esquinas redondeadas y, con
/// contraste alto, un borde visible.
class SpectrumCard extends StatelessWidget {
  const SpectrumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final content = Padding(padding: padding, child: child);
    return Material(
      color: color ?? p.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: p.border, width: p.highContrast ? 1.5 : 1),
      ),
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
