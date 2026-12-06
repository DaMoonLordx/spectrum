// Importa los widgets principales de Flutter.
import 'package:flutter/material.dart';

// Importa el contenedor de dependencias de la aplicación.
import '../di/injector.dart';

// Importa colores, gradientes y utilidades del tema.
import '../theme/app_theme.dart';

/// Widget que muestra el avatar de un usuario.
///
/// Comportamiento:
/// - Si el usuario tiene una foto de perfil disponible, la muestra.
/// - Si no existe una foto, muestra la inicial del nombre.
/// - Cada usuario tiene un degradado consistente basado en su nombre.
/// - Puede utilizar el color de acento actual mediante [useAccent].
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.size = 48,
    this.useAccent = false,
    this.userId,
  });

  /// Nombre de la persona.
  final String name;

  /// Tamaño del avatar en píxeles.
  final double size;

  /// Indica si debe utilizarse el gradiente principal
  /// del tema activo.
  final bool useAccent;

  /// Identificador del usuario.
  ///
  /// Se utiliza para localizar la foto de perfil
  /// almacenada en Supabase.
  final String? userId;

  @override
  Widget build(BuildContext context) {
    // Elimina espacios innecesarios.
    final trimmed = name.trim();

    // Obtiene la primera letra del nombre.
    final letter = trimmed.isEmpty
        ? '?'
        : trimmed[0].toUpperCase();

    // Selecciona el gradiente del avatar.
    final gradient = useAccent
        ? context.palette.gradient
        : AppColors.gradientFor(trimmed);

    /// Avatar por defecto basado en una inicial.
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: gradient,
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    final id = userId;

    // Si no existe un ID válido o el sistema de
    // avatares no está disponible, muestra la inicial.
    if (id == null ||
        id.isEmpty ||
        !Injector.avatars.isAvailable) {
      return initial;
    }

    // Escucha cambios en el controlador de avatares.
    return ListenableBuilder(
      listenable: Injector.avatars,
      builder: (context, _) {
        // Obtiene la URL de la foto.
        final url =
            Injector.avatars.urlFor(id);

        // Si no hay foto disponible, muestra la inicial.
        if (url == null) {
          return initial;
        }

        return ClipOval(
          child: SizedBox(
            width: size,
            height: size,

            // Carga la imagen desde internet.
            child: Image.network(
              url,

              // Fuerza la actualización cuando la URL cambia.
              key: ValueKey(url),

              // Ajusta la imagen al espacio disponible.
              fit: BoxFit.cover,

              // Evita parpadeos al actualizar la imagen.
              gaplessPlayback: true,

              // Mientras carga la imagen,
              // muestra el avatar con inicial.
              loadingBuilder:
                  (_, child, progress) =>
                      progress == null
                          ? child
                          : initial,

              // Si ocurre un error al cargar la imagen.
              errorBuilder: (_, _, _) {
                // Marca al usuario como alguien sin foto
                // para evitar solicitudes repetidas.
                WidgetsBinding.instance
                    .addPostFrameCallback(
                  (_) => Injector.avatars
                      .markMissing(id),
                );

                return initial;
              },
            ),
          ),
        );
      },
    );
  }
}
