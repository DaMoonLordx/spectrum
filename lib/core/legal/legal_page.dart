import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/sub_page.dart';
import 'legal_texts.dart';

/// Pantalla que muestra el aviso de privacidad o los términos completos.
class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.title, required this.sections});

  final String title;
  final List<LegalSection> sections;

  static Future<void> showPrivacy(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LegalPage(
              title: LegalTexts.privacyTitle, sections: LegalTexts.privacy),
        ),
      );

  static Future<void> showData(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LegalPage(
              title: LegalTexts.dataTitle, sections: LegalTexts.data),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SubPage(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in sections) ...[
            Text(s.title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.body, style: TextStyle(color: p.textMuted, height: 1.4)),
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }
}
