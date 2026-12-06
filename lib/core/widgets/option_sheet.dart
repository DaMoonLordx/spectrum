// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Importa la paleta de colores personalizada.
import '../theme/app_theme.dart';

/// Representa una opción seleccionable dentro de una hoja modal.
///
/// Se utiliza en listas como:
/// - Idiomas
/// - Regiones
/// - Servicios de música
/// - Configuraciones similares
class SheetOption<T> {
  const SheetOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.enabled = true,
  });

  /// Valor que será devuelto al seleccionar la opción.
  final T value;

  /// Texto principal mostrado al usuario.
  final String label;

  /// Texto secundario opcional.
  final String? subtitle;

  /// Indica si la opción está habilitada.
  final bool enabled;
}

/// Muestra una hoja inferior con una lista de opciones.
///
/// Devuelve el valor de la opción seleccionada o `null`
/// si la ventana se cierra sin elegir nada.
Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetOption<T>> options,
  T? selected,
}) {
  return showModalBottomSheet<T>(
    context: context,

    // Permite que la hoja adapte su tamaño.
    isScrollControlled: true,

    backgroundColor: context.palette.surface,

    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(28),
      ),
    ),

    builder: (ctx) {
      final p = ctx.palette;

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(

            // Altura máxima del 75% de la pantalla.
            maxHeight:
                MediaQuery.of(ctx).size.height * 0.75,
          ),

          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [

              // Título de la hoja.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  24,
                  24,
                  24,
                  8,
                ),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              // Lista de opciones.
              Flexible(
                child: ListView(
                  shrinkWrap: true,

                  padding:
                      const EdgeInsets.only(
                    bottom: 12,
                  ),

                  children: [
                    for (final option in options)
                      ListTile(

                        // Habilita o deshabilita la opción.
                        enabled: option.enabled,

                        title: Text(option.label),

                        // Subtítulo opcional.
                        subtitle:
                            option.subtitle == null
                                ? null
                                : Text(
                                    option.subtitle!,
                                  ),

                        // Marca la opción seleccionada.
                        trailing:
                            option.value == selected
                                ? Icon(
                                    Icons.check,
                                    color: p.accent,
                                  )
                                : null,

                        // Devuelve el valor seleccionado.
                        onTap: option.enabled
                            ? () => Navigator.of(ctx)
                                .pop(option.value)
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Muestra un cuadro de diálogo para capturar
/// una entrada corta de texto.
///
/// Ejemplos:
/// - Añadir artista favorito.
/// - Agregar etiqueta.
/// - Escribir un nombre personalizado.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  required String label,
  String confirmLabel = 'Añadir',
  int maxLength = 40,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      label: label,
      confirmLabel: confirmLabel,
      maxLength: maxLength,
    ),
  );
}

/// Diálogo interno para capturar texto.
class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.maxLength,
  });

  /// Título mostrado en la ventana.
  final String title;

  /// Etiqueta del campo de texto.
  final String label;

  /// Texto mostrado en el botón principal.
  final String confirmLabel;

  /// Longitud máxima permitida.
  final int maxLength;

  @override
  State<_TextPromptDialog> createState() =>
      _TextPromptDialogState();
}

class _TextPromptDialogState
    extends State<_TextPromptDialog> {

  /// Controlador del campo de texto.
  final _controller = TextEditingController();

  /// Mensaje de error actual.
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Valida y envía el texto introducido.
  void _submit() {
    final value =
        _controller.text.trim();

    // Requiere un mínimo de dos caracteres.
    if (value.length < 2) {
      setState(() {
        _error =
            'Escribe al menos 2 caracteres';
      });
      return;
    }

    // Devuelve el valor al cerrar el diálogo.
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return AlertDialog(
      backgroundColor: p.surface,

      // Título del diálogo.
      title: Text(widget.title),

      // Campo de entrada.
      content: TextField(
        controller: _controller,

        // Obtiene el foco automáticamente.
        autofocus: true,

        // Límite de caracteres.
        maxLength: widget.maxLength,

        // Capitaliza palabras automáticamente.
        textCapitalization:
            TextCapitalization.words,

        // Permite enviar con el teclado.
        onSubmitted: (_) => _submit(),

        // Limpia el mensaje de error al escribir.
        onChanged: (_) {
          if (_error != null) {
            setState(() {
              _error = null;
            });
          }
        },

        decoration: InputDecoration(
          labelText: widget.label,
          errorText: _error,
        ),
      ),

      // Botones de acción.
      actions: [

        // Cierra el diálogo sin guardar.
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),

        // Confirma la acción.
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.confirmLabel,
          ),
        ),
      ],
    );
  }
}
