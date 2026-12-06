// Importa los widgets y componentes de Flutter.
import 'package:flutter/material.dart';

// Importa la paleta de colores y estilos personalizados de la aplicación.
import '../theme/app_theme.dart';

// Importa la plantilla base utilizada para las subpáginas.
import '../widgets/sub_page.dart';

// Importa los textos legales (aviso de privacidad y tratamiento de datos).
import 'legal_texts.dart';

/// Pantalla encargada de mostrar documentos legales completos,
/// como el aviso de privacidad o los términos de tratamiento de datos.
class LegalPage extends StatelessWidget {
  const LegalPage({
    super.key,
    required this.title,
    required this.sections,
  });

  /// Título que aparecerá en la parte superior de la página.
  final String title;

  /// Lista de secciones que componen el documento legal.
  final List<LegalSection> sections;

  /// Abre la página del Aviso de Privacidad.
  static Future<void> showPrivacy(BuildContext context) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LegalPage(
            title: LegalTexts.privacyTitle,
            sections: LegalTexts.privacy,
          ),
        ),
      );

  /// Abre la página de Tratamiento de Datos y Términos.
  static Future<void> showData(BuildContext context) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const LegalPage(
            title: LegalTexts.dataTitle,
            sections: LegalTexts.data,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return SubPage(
      // Título mostrado en la barra superior.
      title: title,

      // Contenido principal de la página.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // Recorre cada sección del documento legal.
          for (final s in sections) ...[

            // Título de la sección.
            Text(
              s.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 6),

            // Contenido o descripción de la sección.
            Text(
              s.body,
              style: TextStyle(
                color: p.textMuted,
                height: 1.4,
              ),
            ),

            // Espacio entre secciones.
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }
}
