/// Error al hablar con Spotify o Deezer, con un mensaje listo para mostrar.
class MusicApiException implements Exception {
  MusicApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Género musical de Spotify.
/// [query] es el nombre que entiende el buscador de Spotify (`genre:"..."`)
/// y [name] el que se muestra y se guarda en el perfil.
class MusicGenre {
  const MusicGenre({required this.query, required this.name});

  final String query;
  final String name;
}

/// Artista real de Spotify.
class MusicArtist {
  const MusicArtist({required this.id, required this.name, this.pictureUrl});

  final String id;
  final String name;
  final String? pictureUrl;
}
