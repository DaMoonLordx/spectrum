import '../../music/data/music_models.dart';

/// Listas fijas para formularios de perfil y cuenta.
/// Las canciones y artistas NO están aquí: vienen de la API de Spotify
/// (ver `features/music/data/spotify_api.dart`).
class MusicCatalog {
  MusicCatalog._();

  /// Géneros reales de Spotify. Spotify ya no da a las apps nuevas la lista
  /// de géneros, así que se usan sus nombres oficiales con el filtro
  /// `genre:"..."` del buscador. [MusicGenre.name] es lo que se muestra y se
  /// guarda (y se compara entre personas).
  static const List<MusicGenre> genres = [
    MusicGenre(query: 'pop', name: 'Pop'),
    MusicGenre(query: 'reggaeton', name: 'Reggaetón'),
    MusicGenre(query: 'latin', name: 'Latina'),
    MusicGenre(query: 'regional mexican', name: 'Regional mexicano'),
    MusicGenre(query: 'corridos tumbados', name: 'Corridos tumbados'),
    MusicGenre(query: 'banda', name: 'Banda'),
    MusicGenre(query: 'cumbia', name: 'Cumbia'),
    MusicGenre(query: 'rock', name: 'Rock'),
    MusicGenre(query: 'rock en espanol', name: 'Rock en español'),
    MusicGenre(query: 'indie', name: 'Indie'),
    MusicGenre(query: 'alternative', name: 'Alternativo'),
    MusicGenre(query: 'hip hop', name: 'Hip hop'),
    MusicGenre(query: 'r&b', name: 'R&B'),
    MusicGenre(query: 'edm', name: 'Electrónica'),
    MusicGenre(query: 'k-pop', name: 'K-pop'),
    MusicGenre(query: 'salsa', name: 'Salsa'),
    MusicGenre(query: 'bachata', name: 'Bachata'),
    MusicGenre(query: 'jazz', name: 'Jazz'),
    MusicGenre(query: 'metal', name: 'Metal'),
    MusicGenre(query: 'classical', name: 'Clásica'),
    MusicGenre(query: 'lo-fi', name: 'Lo-fi'),
  ];

  /// El género por el nombre que se guarda en el perfil, o null.
  static MusicGenre? genreNamed(String name) {
    for (final g in genres) {
      if (g.name == name) return g;
    }
    return null;
  }

  static const List<String> cities = [
    'Guanajuato', 'León', 'Irapuato', 'Celaya', 'Querétaro', 'Ciudad de México',
  ];

  static const List<String> regions = [
    'México', 'España', 'Argentina', 'Colombia', 'Chile', 'Perú',
    'Estados Unidos',
  ];
}
