import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/di/injector.dart';
import 'core/routes/app_router.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/domain/settings_models.dart';

class SpectrumApp extends StatelessWidget {
  const SpectrumApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = Injector.appearance;
    // La app entera se redibuja al cambiar tema, acento, tamaño de texto...
    return ListenableBuilder(
      listenable: appearance,
      builder: (context, _) {
        final s = appearance.settings;
        return MaterialApp(
          title: 'Spectrum',
          navigatorKey: AppNav.navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(
            brightness: Brightness.light,
            accentIndex: s.accentIndex,
            highContrast: s.highContrast,
          ),
          darkTheme: AppTheme.build(
            brightness: Brightness.dark,
            accentIndex: s.accentIndex,
            highContrast: s.highContrast,
          ),
          themeMode: switch (s.themeMode) {
            AppThemeMode.dark => ThemeMode.dark,
            AppThemeMode.light => ThemeMode.light,
            AppThemeMode.system => ThemeMode.system,
          },
          locale: const Locale('es'),
          supportedLocales: const [Locale('es'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler:
                    TextScaler.linear(mq.textScaler.scale(1) * s.textScale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          initialRoute: AppRoutes.splash,
          onGenerateRoute: AppRouter.onGenerateRoute,
        );
      },
    );
  }
}
