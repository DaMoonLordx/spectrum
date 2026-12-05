import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/widgets/option_sheet.dart';

String languageLabel(String code) => switch (code) {
      'es' => 'Español',
      'en' => 'English',
      _ => code,
    };

/// Hoja para elegir idioma. Por ahora solo Español está disponible.
Future<void> pickLanguage(BuildContext context) async {
  final settings = Injector.userSettings;
  final value = await showOptionSheet<String>(
    context,
    title: 'Idioma',
    selected: settings.account.language,
    options: const [
      SheetOption(value: 'es', label: 'Español'),
      SheetOption(
          value: 'en', label: 'English', subtitle: 'Próximamente', enabled: false),
    ],
  );
  if (value == null) return;
  settings.updateAccount(settings.account.copyWith(language: value));
}
