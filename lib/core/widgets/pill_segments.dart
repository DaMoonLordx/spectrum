// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Importa la paleta de colores personalizada.
import '../theme/app_theme.dart';

/// Chip con forma de píldora.
///
/// Se utiliza para mostrar opciones seleccionables
/// dentro de formularios y filtros.
///
/// Cuando está seleccionado utiliza el color de acento
/// de la aplicación.
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  /// Texto mostrado dentro del chip.
  final String label;

  /// Indica si el chip está seleccionado.
  final bool selected;

  /// Acción que se ejecuta al pulsar el chip.
  final VoidCallback? onTap;

  /// Ícono opcional mostrado antes del texto.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Color del contenido según el estado.
    final fg = selected
        ? p.onAccent
        : p.text;

    return Material(
      // Color de fondo según selección.
      color: selected
          ? p.accent
          : p.field,

      // Forma completamente redondeada.
      shape: const StadiumBorder(),

      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 11,
          ),

          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [

              // Muestra el ícono si existe.
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: fg,
                ),
                const SizedBox(width: 6),
              ],

              // Texto principal del chip.
              Flexible(
                child: Text(
                  label,

                  overflow:
                      TextOverflow.ellipsis,

                  style: TextStyle(
                    color: fg,
                    fontWeight:
                        FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grupo de chips para seleccionar una única opción.
///
/// Similar a un RadioButton, pero con una apariencia
/// más moderna basada en píldoras.
///
/// Solo una opción puede estar seleccionada al mismo tiempo.
class SingleChoiceChips<T> extends StatelessWidget {
  const SingleChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.labelOf,
  });

  /// Lista de opciones disponibles.
  final List<T> options;

  /// Opción actualmente seleccionada.
  final T selected;

  /// Se ejecuta cuando el usuario selecciona una opción.
  final ValueChanged<T> onChanged;

  /// Permite personalizar el texto mostrado para cada opción.
  ///
  /// Si no se proporciona, se utiliza `toString()`.
  final String Function(T)? labelOf;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      // Espaciado horizontal entre chips.
      spacing: 8,

      // Espaciado vertical cuando saltan de línea.
      runSpacing: 8,

      children: [

        // Crea un chip para cada opción.
        for (final option in options)
          PillChip(
            label:
                labelOf?.call(option) ??
                '$option',

            selected:
                option == selected,

            onTap: () =>
                onChanged(option),
          ),
      ],
    );
  }
}
