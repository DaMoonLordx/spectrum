import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/spectrum_logo.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);

  @override
  void initState() {
    super.initState();
    _boot();
  }

  /// Muestra el splash al menos 2.4 s y, mientras tanto, recupera la sesión
  /// guardada: con sesión → dashboard de su rol; sin sesión → bienvenida.
  Future<void> _boot() async {
    final minimum = Future<void>.delayed(const Duration(milliseconds: 2400));
    await Injector.authController.restore();
    await minimum;
    if (!mounted) return;
    final hasSession = Injector.authController.user != null;
    Navigator.of(context).pushReplacementNamed(
      hasSession ? AppRoutes.home : AppRoutes.welcome,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: GradientBackground(
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.85, end: 1).animate(_fade),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SpectrumLogo(),
                  const SizedBox(height: 28),
                  const GradientTitle('Spectrum', size: 52),
                  const SizedBox(height: 8),
                  Text(
                    'Encuentra tu frecuencia',
                    style: TextStyle(fontSize: 18, color: p.highlight),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Conecta con personas que vibran\nen tu misma onda musical.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
