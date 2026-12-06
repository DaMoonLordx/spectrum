// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Permite controlar el estilo de la barra de estado
// (iconos claros u oscuros).
import 'package:flutter/services.dart';

// Importa la paleta de colores personalizada.
import '../theme/app_theme.dart';

/// Fondo reutilizable con un efecto de brillo radial.
///
/// Replica el fondo mostrado en los mockups de Spectrum,
/// creando una iluminación suave en la parte superior
/// que se desvanece hacia el fondo principal.
///
/// Se adapta automáticamente a los temas:
/// - Claro
/// - Oscuro
class GradientBackground extends StatelessWidget {
  const GradientBackground({
    super.key,
    required this.child,
  });

  /// Contenido que se mostrará encima del fondo.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Determina si el tema actual es oscuro.
    final dark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Ajusta el color de los iconos de la barra de estado
      // según el tema activo.
      value: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,

      child: Container(
        width: double.infinity,
        height: double.infinity,

        decoration: BoxDecoration(

          // Gradiente radial que genera el resplandor superior.
          gradient: RadialGradient(

            // Posiciona el centro ligeramente encima
            // del área visible para crear el efecto glow.
            center: const Alignment(0, -1.1),

            // Tamaño del resplandor.
            radius: 1.3,

            colors: [

              // Color brillante superior.
              p.backgroundGlow,

              // Color principal del fondo.
              p.background,
            ],

            // Punto donde comienza a desaparecer el brillo.
            stops: const [
              0.0,
              0.75,
            ],
          ),
        ),

        // Contenido principal de la pantalla.
        child: child,
      ),
    );
  }
}
