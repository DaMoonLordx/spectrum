// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Importa la paleta de colores personalizada.
import '../theme/app_theme.dart';

/// Widget reutilizable para mostrar estados vacíos.
///
/// Se utiliza cuando no hay contenido disponible
/// y se quiere informar al usuario de forma clara.
///
/// Ejemplos:
/// - No hay mensajes.
/// - No hay amigos agregados.
/// - No se encontraron resultados.
/// - No hay partidas disponibles.
///
/// Incluye:
/// - Ícono
/// - Título
/// - Descripción
/// - Botón opcional de acción
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  /// Ícono representativo del estado vacío.
  final IconData icon;

  /// Título principal.
  final String title;

  /// Mensaje descriptivo para el usuario.
  final String message;

  /// Texto mostrado en el botón opcional.
  final String? actionLabel;

  /// Acción ejecutada al pulsar el botón.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),

        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            // Círculo decorativo que contiene el ícono.
            Container(
              width: 84,
              height: 84,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                // Fondo suave basado en el color de acento.
                color: p.accent.withAlpha(50),
              ),

              child: Icon(
                icon,
                size: 40,
                color: p.highlight,
              ),
            ),

            const SizedBox(height: 20),

            // Título principal.
            Text(
              title,
              textAlign: TextAlign.center,

              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 8),

            // Mensaje descriptivo.
            Text(
              message,
              textAlign: TextAlign.center,

              style: TextStyle(
                color: p.textMuted,
              ),
            ),

            // Muestra el botón únicamente si existe
            // texto y acción asociada.
            if (actionLabel != null &&
                onAction != null) ...[
              const SizedBox(height: 20),

              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
