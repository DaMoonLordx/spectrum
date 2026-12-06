// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Importa la paleta de colores personalizada de la aplicación.
import '../theme/app_theme.dart';

/// Representa una opción dentro de la barra de navegación.
///
/// Cada elemento está compuesto por:
/// - Un texto descriptivo.
/// - Un ícono.
class NavItem {
  const NavItem(this.label, this.icon);

  /// Nombre mostrado debajo del ícono.
  final String label;

  /// Ícono asociado a la opción.
  final IconData icon;
}

/// Barra de navegación inferior personalizada.
///
/// Tiene un diseño tipo "píldora", similar al mostrado
/// en los mockups de Spectrum.
///
/// Permite navegar entre las secciones principales
/// de la aplicación mostrando:
/// - Ícono
/// - Etiqueta
/// - Estado seleccionado
class SpectrumNavBar extends StatelessWidget {
  const SpectrumNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  /// Lista de elementos de navegación.
  final List<NavItem> items;

  /// Índice actualmente seleccionado.
  final int index;

  /// Función ejecutada cuando cambia la selección.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return SafeArea(
      // Solo respeta la zona segura inferior.
      top: false,

      child: Padding(
        padding: EdgeInsets.fromLTRB(
          items.length > 5 ? 10 : 16,
          4,
          items.length > 5 ? 10 : 16,
          12,
        ),

        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 8,
          ),

          decoration: BoxDecoration(
            color: p.surface,

            // Forma de píldora.
            borderRadius:
                BorderRadius.circular(32),

            border: Border.all(
              color: p.border,
            ),
          ),

          child: Row(
            children: [

              // Genera todos los botones de navegación.
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(

                    // Mejora la accesibilidad.
                    button: true,

                    // Indica cuál elemento está activo.
                    selected: i == index,

                    // Descripción leída por lectores de pantalla.
                    label: items[i].label,

                    child: InkResponse(
                      onTap: () => onChanged(i),

                      // Área táctil.
                      radius: 36,

                      child: Column(
                        mainAxisSize:
                            MainAxisSize.min,

                        children: [

                          // Contenedor del ícono.
                          Container(
                            padding:
                                EdgeInsets.symmetric(
                              horizontal:
                                  items.length > 5
                                      ? 10
                                      : 16,
                              vertical: 4,
                            ),

                            decoration:
                                BoxDecoration(
                              color: i == index
                                  ? p.accent
                                      .withAlpha(70)
                                  : Colors
                                      .transparent,

                              borderRadius:
                                  BorderRadius
                                      .circular(16),
                            ),

                            child: Icon(
                              items[i].icon,
                              size: 22,

                              color: i == index
                                  ? p.text
                                  : p.textMuted,
                            ),
                          ),

                          const SizedBox(
                            height: 2,
                          ),

                          // Texto del elemento.
                          Text(
                            items[i].label,

                            maxLines: 1,

                            overflow:
                                TextOverflow
                                    .ellipsis,

                            style: TextStyle(
                              fontSize: 11,

                              fontWeight:
                                  i == index
                                      ? FontWeight
                                          .w800
                                      : FontWeight
                                          .w400,

                              color: i == index
                                  ? p.text
                                  : p.textMuted,
                            ),
                          ),
                        ],
                      ),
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
