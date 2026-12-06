// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Proporciona formateadores para restringir la entrada de texto.
import 'package:flutter/services.dart';

// Importa la paleta de colores personalizada de la aplicación.
import '../theme/app_theme.dart';

/// Campo especializado para ingresar códigos numéricos de verificación.
///
/// Puede utilizarse para:
/// - Códigos enviados por correo electrónico.
/// - Códigos SMS.
/// - Aplicaciones de autenticación (2FA).
///
/// El campo solo permite números y limita automáticamente
/// la cantidad máxima de caracteres.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.label,
    this.maxLength = 6,
  });

  /// Controlador del campo de texto.
  final TextEditingController controller;

  /// Se ejecuta cada vez que cambia el contenido.
  final ValueChanged<String>? onChanged;

  /// Se ejecuta cuando el usuario confirma el código.
  final ValueChanged<String>? onSubmitted;

  /// Determina si el campo obtiene el foco automáticamente.
  final bool autofocus;

  /// Texto mostrado como etiqueta del campo.
  final String? label;

  /// Longitud máxima permitida.
  ///
  /// Valores habituales:
  /// - 6 para autenticación en dos pasos.
  /// - 6 a 8 para códigos enviados por correo.
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return TextField(
      // Controlador que almacena el valor ingresado.
      controller: controller,

      // Activa el foco automáticamente al abrir la pantalla.
      autofocus: autofocus,

      // Muestra un teclado numérico.
      keyboardType: TextInputType.number,

      // Centra visualmente el código.
      textAlign: TextAlign.center,

      // Permite que Android/iOS detecten códigos OTP automáticamente.
      autofillHints: const [
        AutofillHints.oneTimeCode,
      ],

      // Restricciones de entrada.
      inputFormatters: [
        // Solo números.
        FilteringTextInputFormatter.digitsOnly,

        // Limita la longitud máxima.
        LengthLimitingTextInputFormatter(
          maxLength,
        ),
      ],

      // Estilo del código escrito.
      style: TextStyle(
        fontSize: maxLength > 6 ? 28 : 32,
        fontWeight: FontWeight.w800,

        // Aumenta la separación de caracteres para facilitar la lectura.
        letterSpacing: maxLength > 6 ? 8 : 12,
      ),

      // Evento al modificar el contenido.
      onChanged: onChanged,

      // Evento al presionar "Aceptar" o "Enter".
      onSubmitted: onSubmitted,

      decoration: InputDecoration(
        // Etiqueta opcional.
        labelText: label,

        // Texto de ejemplo.
        hintText: '······',

        // Estilo del placeholder.
        hintStyle: TextStyle(
          color: p.textMuted,
          letterSpacing: 12,
          fontSize: 32,
        ),
      ),
    );
  }
}
