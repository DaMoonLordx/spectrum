import '../../../dashboard/domain/entities/dashboard_entities.dart';

/// Dificultad de los minijuegos (afecta al tiempo por pregunta).
enum GameDifficulty {
  easy('Fácil', 20),
  medium('Media', 15),
  hard('Difícil', 10);

  const GameDifficulty(this.label, this.secondsPerQuestion);

  final String label;
  final int secondsPerQuestion;

  static GameDifficulty fromName(Object? name) {
    for (final d in GameDifficulty.values) {
      if (d.name == name) return d;
    }
    return GameDifficulty.medium;
  }
}

enum GameType {
  trivia('Trivia musical', 'Cultura musical y "¿quién canta?"', 'trivia', '?'),
  guessSong('Adivina la canción', 'Escucha 30 s y elige el título', 'adivina_cancion', '🎧'),
  completeTitle('Completa el título', 'Encuentra la palabra que falta', 'completa_titulo', 'Aa'),
  whoSings('¿Quién canta?', 'Te damos la canción, tú el artista', 'quien_canta', '🎤'),
  guessArtist('Adivina el artista', 'Escucha y di quién es', 'adivina_artista', '🔊'),
  coverGuess('Por la portada', 'Reconoce la canción por su portada', 'portada', '🖼️'),
  releaseYear('¿En qué año salió?', 'Viaja por las décadas', 'anio', '📅'),
  intruder('El intruso', 'Encuentra la canción que no es del artista', 'intruso', '🕵️'),
  lightning('Ronda relámpago', '6 segundos por pregunta, puntos dobles', 'relampago', '⚡'),
  mix('Mezcla', 'Un poco de todos los modos', 'mezcla', '🎲');

  const GameType(this.title, this.tagline, this.dbName, this.icon);

  final String title;
  final String tagline;

  /// Nombre en la base de datos (tipo game_type de Supabase).
  final String dbName;

  /// Emoji o texto corto de la tarjeta.
  final String icon;

  static GameType? fromDb(Object? value) {
    for (final g in GameType.values) {
      if (g.dbName == value) return g;
    }
    return null;
  }

  static GameType? tryFromName(Object? name) {
    for (final g in GameType.values) {
      if (g.name == name) return g;
    }
    return null;
  }
}

/// Pregunta de cualquiera de los minijuegos.
class GameQuestion {
  const GameQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.song,
    this.autoplay = false,
    this.showCover = false,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;

  /// Canción real de la pregunta (audio y portada), si la hay.
  final SharedSong? song;

  /// Suena la muestra de 30 s al mostrar la pregunta.
  final bool autoplay;

  /// La portada se ve ANTES de responder (modo "Por la portada").
  final bool showCover;

  /// Identificador estable de la pregunta (pregunta + respuesta correcta).
  /// Sirve para no dar puntos otra vez por una pregunta ya acertada.
  String get id {
    var a = 0x811c9dc5;
    var b = 0x9e3779b1;
    for (final c in '$prompt|${options[correctIndex]}'.codeUnits) {
      a = ((a ^ c) * 0x01000193) & 0xFFFFFFFF;
      b = ((b ^ c) * 0x85ebca6b) & 0xFFFFFFFF;
    }
    return a.toRadixString(16).padLeft(8, '0') + b.toRadixString(16).padLeft(8, '0');
  }
}

/// Perfil musical del cliente (lo que ven las demás personas).
class MusicProfile {
  const MusicProfile({
    required this.username,
    required this.age,
    required this.city,
    required this.bio,
    required this.genres,
    required this.artists,
    required this.songs,
    required this.favoriteGames,
    required this.difficulty,
    required this.musicService,
    required this.setupDone,
  });

  final String username;
  final int age;
  final String city;
  final String bio;
  final List<String> genres;
  final List<String> artists;
  final List<SharedSong> songs;
  final List<GameType> favoriteGames;
  final GameDifficulty difficulty;

  /// Ya no se usa (antes era un servicio simulado). Se conserva por compatibilidad.
  final String? musicService;
  final bool setupDone;

  static const int maxGenres = 5;
  static const int maxSongs = 6;

  MusicProfile copyWith({
    String? username,
    int? age,
    String? city,
    String? bio,
    List<String>? genres,
    List<String>? artists,
    List<SharedSong>? songs,
    List<GameType>? favoriteGames,
    GameDifficulty? difficulty,
    String? musicService,
    bool clearMusicService = false,
    bool? setupDone,
  }) {
    return MusicProfile(
      username: username ?? this.username,
      age: age ?? this.age,
      city: city ?? this.city,
      bio: bio ?? this.bio,
      genres: genres ?? this.genres,
      artists: artists ?? this.artists,
      songs: songs ?? this.songs,
      favoriteGames: favoriteGames ?? this.favoriteGames,
      difficulty: difficulty ?? this.difficulty,
      musicService:
          clearMusicService ? null : (musicService ?? this.musicService),
      setupDone: setupDone ?? this.setupDone,
    );
  }

  Map<String, dynamic> toJson() => {
        'username': username,
        'age': age,
        'city': city,
        'bio': bio,
        'genres': genres,
        'artists': artists,
        'songs': songs.map((s) => s.toJson()).toList(),
        'favoriteGames': favoriteGames.map((g) => g.name).toList(),
        'difficulty': difficulty.name,
        'musicService': musicService,
        'setupDone': setupDone,
      };

  factory MusicProfile.fromJson(Map<String, dynamic> json) {
    List<String> strings(Object? v) =>
        v is List ? v.map((e) => '$e').toList() : <String>[];
    final songs = json['songs'];
    final games = json['favoriteGames'];
    return MusicProfile(
      username: '${json['username'] ?? ''}',
      age: json['age'] is int ? json['age'] as int : 18,
      city: '${json['city'] ?? ''}',
      bio: '${json['bio'] ?? ''}',
      genres: strings(json['genres']),
      artists: strings(json['artists']),
      songs: songs is List
          ? songs
              .whereType<Map<String, dynamic>>()
              .map(SharedSong.fromJson)
              .toList()
          : <SharedSong>[],
      favoriteGames: games is List
          ? games.map(GameType.tryFromName).whereType<GameType>().toList()
          : <GameType>[],
      difficulty: GameDifficulty.fromName(json['difficulty']),
      musicService:
          json['musicService'] is String ? json['musicService'] as String : null,
      setupDone: json['setupDone'] == true,
    );
  }
}

/// Mensaje de una conversación. Puede ser texto o una canción compartida.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromMe,
    required this.sentAt,
    this.text = '',
    this.song,
  });

  final String id;
  final bool fromMe;
  final DateTime sentAt;
  final String text;
  final SharedSong? song;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromMe': fromMe,
        'sentAt': sentAt.toIso8601String(),
        'text': text,
        'song': song?.toJson(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final song = json['song'];
    return ChatMessage(
      id: '${json['id']}',
      fromMe: json['fromMe'] == true,
      sentAt: DateTime.tryParse('${json['sentAt']}') ?? DateTime.now(),
      text: '${json['text'] ?? ''}',
      song: song is Map<String, dynamic> ? SharedSong.fromJson(song) : null,
    );
  }
}

/// Récords y racha de los minijuegos.
class GameStats {
  const GameStats({
    this.best = const {},
    this.streak = 0,
    this.lastDay,
    this.gamesPlayed = 0,
    this.totalPoints = 0,
  });

  final Map<String, int> best;
  final int streak;

  /// Último día jugado (yyyy-MM-dd).
  final String? lastDay;
  final int gamesPlayed;

  /// Puntos acumulados de todas las partidas (para el rango).
  final int totalPoints;

  int bestOf(GameType type) => best[type.name] ?? 0;

  int get totalRecord => best.values.fold(0, (a, b) => a + b);

  GameStats copyWith({
    Map<String, int>? best,
    int? streak,
    String? lastDay,
    int? gamesPlayed,
    int? totalPoints,
  }) =>
      GameStats(
        best: best ?? this.best,
        streak: streak ?? this.streak,
        lastDay: lastDay ?? this.lastDay,
        gamesPlayed: gamesPlayed ?? this.gamesPlayed,
        totalPoints: totalPoints ?? this.totalPoints,
      );

  Map<String, dynamic> toJson() => {
        'best': best,
        'streak': streak,
        'lastDay': lastDay,
        'gamesPlayed': gamesPlayed,
        'totalPoints': totalPoints,
      };

  factory GameStats.fromJson(Map<String, dynamic> json) {
    final raw = json['best'];
    final best = <String, int>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is int) best['$k'] = v;
      });
    }
    return GameStats(
      best: best,
      streak: json['streak'] is int ? json['streak'] as int : 0,
      lastDay: json['lastDay'] is String ? json['lastDay'] as String : null,
      gamesPlayed: json['gamesPlayed'] is int ? json['gamesPlayed'] as int : 0,
      totalPoints: json['totalPoints'] is int ? json['totalPoints'] as int : 0,
    );
  }
}
