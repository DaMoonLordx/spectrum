// Permite trabajar con datos binarios (como imágenes).
import 'dart:typed_data';

// Proporciona herramientas para notificar cambios a la interfaz.
import 'package:flutter/foundation.dart';

// Cliente de Supabase utilizado para almacenamiento y acceso a archivos.
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Controlador encargado de gestionar las fotos de perfil.
///
/// Las imágenes se almacenan en Supabase Storage dentro del bucket público
/// llamado "avatars".
///
/// Cada usuario guarda su foto siguiendo la estructura:
/// `<userId>/avatar.jpg`
///
/// Gracias a esto, cualquier parte de la aplicación puede obtener
/// fácilmente la foto de cualquier usuario conociendo únicamente su ID.
///
/// Si Supabase no está disponible (modo demostración),
/// las funciones relacionadas con fotos no estarán disponibles.
class AvatarController extends ChangeNotifier {
  AvatarController(this._client);

  /// Cliente de Supabase utilizado para acceder al almacenamiento.
  final sb.SupabaseClient? _client;

  /// Nombre del bucket donde se almacenan los avatares.
  static const _bucket = 'avatars';

  /// Nombre fijo del archivo de avatar.
  static const _file = 'avatar.jpg';

  /// Guarda una versión por usuario para forzar la actualización
  /// de la imagen cuando se reemplaza.
  final Map<String, int> _version = {};

  /// Usuarios que no tienen foto de perfil durante la sesión actual.
  ///
  /// Esto evita intentar cargar una imagen inexistente repetidamente.
  final Set<String> _missing = {};

  /// Indica si la funcionalidad de fotos está disponible.
  bool get isAvailable => _client != null;

  /// Obtiene la URL pública de la foto de perfil de un usuario.
  ///
  /// Devuelve `null` si:
  /// - No existe cliente Supabase.
  /// - El ID es inválido.
  /// - Se sabe que el usuario no tiene foto.
  String? urlFor(String? userId) {
    final c = _client;

    if (c == null ||
        userId == null ||
        userId.isEmpty ||
        _missing.contains(userId)) {
      return null;
    }

    // Obtiene la URL pública base.
    final base = c.storage
        .from(_bucket)
        .getPublicUrl('$userId/$_file');

    // Añade un parámetro de versión para forzar recarga
    // cuando se actualiza la imagen.
    final v = _version[userId];

    return v == null
        ? base
        : '$base?v=$v';
  }

  /// Marca a un usuario como alguien que no tiene foto.
  ///
  /// Se utiliza cuando una descarga falla para evitar
  /// intentos repetidos durante la misma sesión.
  void markMissing(String userId) => _missing.add(userId);

  /// Sube o reemplaza la foto de perfil de un usuario.
  ///
  /// Parámetros:
  /// - [userId]: ID del propietario de la imagen.
  /// - [bytes]: Datos binarios de la imagen.
  /// - [mime]: Tipo MIME (image/jpeg, image/png, etc.).
  Future<void> upload(
    String userId,
    Uint8List bytes,
    String mime,
  ) async {
    final c = _client;

    if (c == null) {
      throw StateError(
        'Las fotos necesitan Supabase',
      );
    }

    // Sube la imagen y reemplaza la existente si ya hay una.
    await c.storage.from(_bucket).uploadBinary(
          '$userId/$_file',
          bytes,
          fileOptions: sb.FileOptions(
            contentType: mime,

            // Permite sobrescribir el archivo existente.
            upsert: true,

            // Tiempo de caché del navegador.
            cacheControl: '300',
          ),
        );

    // El usuario ya no debe considerarse sin foto.
    _missing.remove(userId);

    // Actualiza la versión para forzar la recarga.
    _version[userId] =
        DateTime.now().millisecondsSinceEpoch;

    // Notifica cambios a la interfaz.
    notifyListeners();
  }

  /// Elimina la foto de perfil de un usuario.
  Future<void> remove(String userId) async {
    final c = _client;

    if (c == null) return;

    // Elimina el archivo del almacenamiento.
    await c.storage.from(_bucket).remove([
      '$userId/$_file',
    ]);

    // Marca al usuario como alguien sin foto.
    _missing.add(userId);

    // Elimina el control de versión.
    _version.remove(userId);

    // Actualiza los widgets que dependen de este controlador.
    notifyListeners();
  }
}
