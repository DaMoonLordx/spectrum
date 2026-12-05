import 'package:flutter/material.dart';

import '../di/injector.dart';
import '../routes/app_routes.dart';
import '../theme/app_theme.dart';
import 'gradient_button.dart';

/// Diálogo de confirmación con el estilo del mockup "¿Cerrar sesión?".
/// Devuelve true si la persona confirma.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancelar',
  IconData icon = Icons.priority_high,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return Dialog(
        backgroundColor: p.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: p.border),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.danger.withAlpha(50),
                ),
                child: Icon(icon, size: 30, color: p.text),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textMuted, height: 1.35),
              ),
              const SizedBox(height: 22),
              GradientButton(
                label: confirmLabel,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
              const SizedBox(height: 12),
              OutlinedPillButton(
                label: cancelLabel,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Pregunta y, si se confirma, cierra la sesión y vuelve a la bienvenida.
Future<void> confirmAndSignOut(BuildContext context) async {
  final ok = await showConfirmDialog(
    context,
    title: '¿Cerrar sesión?',
    message:
        'Podrás volver a entrar con tu correo y contraseña cuando quieras.',
    confirmLabel: 'Cerrar sesión',
  );
  if (!ok || !context.mounted) return;

  final navigator = Navigator.of(context);
  await Injector.authController.signOut();
  navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
}
