// Permite detectar gestos sobre texto, como toques en enlaces.
import 'package:flutter/gestures.dart';

// Importa los widgets de Flutter.
import 'package:flutter/material.dart';

// Importa los colores y estilos personalizados de la aplicación.
import '../theme/app_theme.dart';

// Importa la página que contiene los documentos legales.
import 'legal_page.dart';

/// Casilla de consentimiento para aceptar el aviso de privacidad
/// y el tratamiento de datos personales.
///
/// Incluye enlaces interactivos para abrir los documentos legales
/// y puede mostrar un mensaje de error cuando el usuario intenta
/// continuar sin aceptar los términos.
class ConsentCheckbox extends StatefulWidget {
  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.showError = false,
  });

  /// Estado actual de la casilla.
  final bool value;

  /// Función que se ejecuta cuando cambia el valor.
  final ValueChanged<bool> onChanged;

  /// Indica si debe mostrarse el mensaje de error.
  final bool showError;

  @override
  State<ConsentCheckbox> createState() => _ConsentCheckboxState();
}

class _ConsentCheckboxState extends State<ConsentCheckbox> {

  /// Reconocedor de gestos para el enlace
  /// "Aviso de privacidad".
  late final TapGestureRecognizer _privacy;

  /// Reconocedor de gestos para el enlace
  /// "tratamiento de datos y términos".
  late final TapGestureRecognizer _data;

  @override
  void initState() {
    super.initState();

    // Configura el enlace que abre el aviso de privacidad.
    _privacy = TapGestureRecognizer()
      ..onTap = () => LegalPage.showPrivacy(context);

    // Configura el enlace que abre la información
    // sobre tratamiento de datos.
    _data = TapGestureRecognizer()
      ..onTap = () => LegalPage.showData(context);
  }

  @override
  void dispose() {
    // Libera recursos de los reconocedores de gestos.
    _privacy.dispose();
    _data.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Estilo visual aplicado a los enlaces.
    final link = TextStyle(
      color: p.accent,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
    );

    return CheckboxListTile(
      // Elimina espacios laterales innecesarios.
      contentPadding: EdgeInsets.zero,

      // Coloca la casilla a la izquierda.
      controlAffinity: ListTileControlAffinity.leading,

      // Valor actual de la casilla.
      value: widget.value,

      // Notifica cambios al widget padre.
      onChanged: (v) => widget.onChanged(v ?? false),

      // Texto principal con enlaces interactivos.
      title: Text.rich(
        TextSpan(
          text: 'He leído y acepto el ',
          children: [

            // Enlace al aviso de privacidad.
            TextSpan(
              text: 'Aviso de privacidad',
              style: link,
              recognizer: _privacy,
            ),

            const TextSpan(text: ' y el '),

            // Enlace al tratamiento de datos y términos.
            TextSpan(
              text: 'tratamiento de mis datos y los términos',
              style: link,
              recognizer: _data,
            ),

            const TextSpan(text: '.'),
          ],
        ),
      ),

      // Muestra un mensaje de error si es necesario.
      subtitle: widget.showError
          ? Text(
              'Debes aceptar para continuar',
              style: TextStyle(
                color: p.danger,
              ),
            )
          : null,
    );
  }
}
