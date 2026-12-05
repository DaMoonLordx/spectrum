import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Botón principal con degradado (usa el color de acento elegido).
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.height = 56,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(32);
    final enabled = onPressed != null && !isLoading;
    return SizedBox(
      width: double.infinity,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration:
                BoxDecoration(gradient: p.gradient, borderRadius: radius),
            child: InkWell(
              borderRadius: radius,
              onTap: enabled ? onPressed : null,
              child: Container(
                height: height,
                alignment: Alignment.center,
                child: isLoading
                    ? SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: p.onAccent,
                          backgroundColor: Colors.transparent,
                        ),
                      )
                    : Text(
                        label,
                        style: TextStyle(
                          color: p.onAccent,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón secundario con borde (Iniciar sesión, Cancelar, Cerrar sesión...).
class OutlinedPillButton extends StatelessWidget {
  const OutlinedPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
    this.height = 56,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final borderColor = color ?? p.accent;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: borderColor, width: 2),
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Botón pequeño con degradado (Jugar, Chat...).
class SmallGradientButton extends StatelessWidget {
  const SmallGradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.minWidth = 84,
  });

  final String label;
  final VoidCallback? onPressed;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(24);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(gradient: p.gradient, borderRadius: radius),
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: Container(
            constraints: BoxConstraints(minWidth: minWidth, minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: p.onAccent,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
