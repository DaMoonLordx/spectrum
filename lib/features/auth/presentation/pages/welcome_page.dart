import 'package:flutter/material.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_logo.dart';

/// Pantalla de bienvenida del mockup: logo + "Crear cuenta" / "Iniciar sesión".
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SpectrumLogo(),
                          const SizedBox(height: 28),
                          const GradientTitle('Spectrum', size: 52),
                          const SizedBox(height: 14),
                          Text(
                            'Encuentra tu frecuencia',
                            style: TextStyle(fontSize: 18, color: p.highlight),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Conecta con personas que vibran en tu\nmisma onda musical.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textMuted, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                GradientButton(
                  label: 'Crear cuenta',
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.register),
                ),
                const SizedBox(height: 14),
                OutlinedPillButton(
                  label: 'Iniciar sesión',
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.login),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
