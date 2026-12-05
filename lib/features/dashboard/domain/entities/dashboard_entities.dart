import '../../../auth/domain/entities/user_role.dart';

/// Persona sugerida por afinidad musical (dashboard Cliente) o conexión.
class MusicMatch {
  const MusicMatch({
    required this.id,
    required this.name,
    required this.age,
    required this.compatibility,
    required this.bio,
    required this.sharedTags,
    this.sharedSongs = const [],
    this.distanceKm = 5,
    this.username,
    this.conversationId,
    this.lastText,
    this.lastSong,
    this.unread = 0,
    this.isFriend = false,
  });

  final String id;
  final String name;

  /// 0 = la persona decidió no mostrar su edad.
  final int age;
  final int compatibility; // 0 - 100
  final String bio;
  final List<String> sharedTags;
  final List<SharedSong> sharedSongs;

  /// 0 = distancia desconocida.
  final int distanceKm;

  // Solo con Supabase (conexiones): usuario, conversación y último mensaje.
  final String? username;
  final String? conversationId;
  final String? lastText;
  final SharedSong? lastSong;
  final int unread;

  /// true si el chat es con un amigo (no una conexión por Descubrir).
  final bool isFriend;

  /// "Nombre, 23" o solo "Nombre" si la edad está oculta.
  String get title => age > 0 ? '$name, $age' : name;
}

/// Usuario administrable (dashboard Admin).
class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool isActive;

  ManagedUser copyWith({bool? isActive}) => ManagedUser(
        id: id,
        name: name,
        email: email,
        role: role,
        isActive: isActive ?? this.isActive,
      );
}

/// Reporte pendiente de moderación (dashboard Operador).
class ModerationReport {
  const ModerationReport({
    required this.id,
    required this.title,
    required this.reportedUser,
    required this.reason,
  });

  final String id;
  final String title;
  final String reportedUser;
  final String reason;
}

/// Resultado de moderar un reporte (formulario del Operador).
class ResolvedReport {
  const ResolvedReport({
    required this.reportId,
    required this.title,
    required this.reportedUser,
    required this.action,
    required this.notes,
    required this.resolvedAt,
    required this.resolvedBy,
  });

  final String reportId;
  final String title;
  final String reportedUser;
  final String action;
  final String notes;
  final DateTime resolvedAt;
  final String resolvedBy;

  Map<String, dynamic> toJson() => {
        'reportId': reportId,
        'title': title,
        'reportedUser': reportedUser,
        'action': action,
        'notes': notes,
        'resolvedAt': resolvedAt.toIso8601String(),
        'resolvedBy': resolvedBy,
      };

  factory ResolvedReport.fromJson(Map<String, dynamic> json) => ResolvedReport(
        reportId: '${json['reportId']}',
        title: '${json['title']}',
        reportedUser: '${json['reportedUser']}',
        action: '${json['action']}',
        notes: '${json['notes']}',
        resolvedAt:
            DateTime.tryParse('${json['resolvedAt']}') ?? DateTime.now(),
        resolvedBy: '${json['resolvedBy']}',
      );
}

/// Canción real del catálogo de Spotify (favoritas, "en común", chat, juegos).
class SharedSong {
  const SharedSong({
    required this.title,
    required this.artist,
    this.id,
    this.artistId,
    this.isrc,
    this.coverUrl,
    this.previewUrl,
    this.year,
  });

  final String title;
  final String artist;

  /// Id de la canción en Spotify.
  final String? id;

  /// Id del artista en Spotify.
  final String? artistId;

  /// Código internacional de la grabación. Sirve para encontrar la MISMA
  /// canción en Deezer y sacar de ahí el audio de 30 s.
  final String? isrc;

  /// Portada del álbum (Spotify).
  final String? coverUrl;

  /// Audio de 30 s (Deezer). Caduca, por eso NO se guarda: el reproductor
  /// lo vuelve a buscar cuando hace falta.
  final String? previewUrl;

  /// Año de lanzamiento (del álbum en Spotify), si se conoce.
  final int? year;

  /// Enlace para abrirla en Spotify.
  /// Si no se conoce el id, abre la búsqueda en Spotify con título y artista.
  String get spotifyUrl => id == null
      ? 'https://open.spotify.com/search/${Uri.encodeComponent('$title $artist')}'
      : 'https://open.spotify.com/track/$id';

  /// Clave para comparar: dos canciones son la misma si tienen el mismo
  /// título y artista (así coinciden también versiones de single y álbum).
  String get key => '${title.trim().toLowerCase()}|${artist.trim().toLowerCase()}';

  SharedSong withPreview(String? url) => SharedSong(
        title: title,
        artist: artist,
        id: id,
        artistId: artistId,
        isrc: isrc,
        coverUrl: coverUrl,
        previewUrl: url,
        year: year,
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'artist': artist,
        if (id != null) 'id': id,
        if (artistId != null) 'artist_id': artistId,
        if (isrc != null) 'isrc': isrc,
        if (coverUrl != null) 'cover': coverUrl,
      };

  factory SharedSong.fromJson(Map<String, dynamic> json) {
    String? opt(Object? v) => (v == null || '$v'.isEmpty) ? null : '$v';
    return SharedSong(
      title: '${json['title'] ?? ''}',
      artist: '${json['artist'] ?? ''}',
      id: opt(json['id']),
      artistId: opt(json['artist_id']),
      isrc: opt(json['isrc']),
      coverUrl: opt(json['cover']),
    );
  }

  @override
  bool operator ==(Object other) => other is SharedSong && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// Pregunta de trivia creada por el admin y jugada por los clientes.
class TriviaQuestion {
  const TriviaQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.difficulty,
    this.game = 'trivia',
  });

  /// Minijuego al que pertenece: 'trivia', 'guessSong' o 'completeTitle'.
  final String game;
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String difficulty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'difficulty': difficulty,
        'game': game,
      };

  /// Devuelve null si el JSON está dañado (así no se rompe la app).
  static TriviaQuestion? tryFromJson(Map<String, dynamic> json) {
    final options = json['options'];
    final correct = json['correctIndex'];
    if (options is! List || correct is! int) return null;
    final list = options.map((e) => '$e').toList();
    if (list.length < 2 || correct < 0 || correct >= list.length) return null;
    return TriviaQuestion(
      id: '${json['id']}',
      question: '${json['question']}',
      options: list,
      correctIndex: correct,
      difficulty: '${json['difficulty']}',
      game: json['game'] is String ? json['game'] as String : 'trivia',
    );
  }
}
