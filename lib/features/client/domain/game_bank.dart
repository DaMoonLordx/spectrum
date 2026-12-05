import 'dart:math';

import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../../music/data/deezer_audio.dart';
import '../../music/data/music_models.dart';
import '../../music/data/spotify_api.dart';
import 'entities/client_entities.dart';
import 'music_catalog.dart';
import 'trivia_facts.dart';

/// Arma las partidas de los minijuegos con canciones REALES de Spotify.
///
/// Para que cada partida sea distinta se mezclan varias fuentes: populares
/// de ahora, populares de tus géneros y una década al azar. El audio de los
/// modos que suenan lo pone Deezer (misma grabación, por ISRC).
class GameBank {
  GameBank._();

  static const int questionsPerGame = 10;

  /// Décadas para variar las preguntas.
  static const List<int> decades = [1970, 1980, 1990, 2000, 2010, 2020];

  /// Segundos por pregunta en la ronda relámpago.
  static const int lightningSeconds = 6;

  /// Arma una partida del modo [type].
  /// Si falla internet, la trivia sigue con preguntas generales y las del
  /// admin; los demás modos lanzan [MusicApiException].
  static Future<List<GameQuestion>> build(
    GameType type, {
    required SpotifyApi api,
    required DeezerAudio audio,
    List<TriviaQuestion> adminTrivias = const [],
    List<String> favoriteGenres = const [],

    /// Ids de preguntas acertadas hace poco: se dejan para el final (no suman puntos).
    Set<String> seen = const {},
    Random? random,
  }) async {
    final rng = random ?? Random();
    final fromAdmin = [
      for (final t in adminTrivias)
        if (t.game == type.name)
          GameQuestion(
            prompt: t.question,
            options: t.options,
            correctIndex: t.correctIndex,
          ),
    ];

    List<SharedSong> pool;
    try {
      pool = await _realSongs(api, favoriteGenres, rng);
    } on MusicApiException {
      if (type != GameType.trivia) rethrow;
      pool = const [];
    }

    // Modos que necesitan audio: se busca el de unas cuantas canciones.
    if (const {GameType.guessSong, GameType.guessArtist, GameType.mix}.contains(type)) {
      final picked = [...pool]..shuffle(rng);
      final withAudio = await audio.withPreviews(picked.take(16).toList());
      pool = [...withAudio, ...picked.skip(16)];
    }

    final List<GameQuestion> questions = switch (type) {
      GameType.trivia => [
          ...whoSings(pool, rng).take(5),
          for (final f in triviaFacts) _shuffleOptions(f, rng),
        ],
      GameType.guessSong => guessSong(pool, rng),
      GameType.completeTitle => completeTitle(pool, rng),
      GameType.whoSings => whoSings(pool, rng),
      GameType.guessArtist => guessArtist(pool, rng),
      GameType.coverGuess => coverGuess(pool, rng),
      GameType.releaseYear =>
        releaseYear(await _decadeSongs(api, favoriteGenres, rng), rng),
      GameType.intruder => intruder(await _artistGroups(api, pool, rng), pool, rng),
      GameType.lightning => _mixOf([
          whoSings(pool, rng),
          coverGuess(pool, rng),
          completeTitle(pool, rng),
        ], rng),
      GameType.mix => _mixOf([
          guessSong(pool, rng),
          guessArtist(pool, rng),
          whoSings(pool, rng),
          coverGuess(pool, rng),
          completeTitle(pool, rng),
          releaseYear(pool, rng),
        ], rng),
    };
    // Sin repetidas dentro de la partida, y primero las que no has acertado hace poco.
    final unique = <String, GameQuestion>{};
    for (final q in [...questions, ...fromAdmin]) {
      unique.putIfAbsent(q.id, () => q);
    }
    final all = unique.values.toList()..shuffle(rng);
    if (all.length < 3) {
      throw MusicApiException('No hay suficientes canciones para este modo. Inténtalo más tarde');
    }
    final fresh = all.where((q) => !seen.contains(q.id)).toList();
    final old = all.where((q) => seen.contains(q.id)).toList();
    final picked = [...fresh, ...old].take(questionsPerGame).toList()..shuffle(rng);
    return picked;
  }

  /// Mezcla el orden de las opciones (la respuesta correcta cambia de lugar).
  static GameQuestion _shuffleOptions(GameQuestion q, Random rng) {
    final correct = q.options[q.correctIndex];
    final options = [...q.options]..shuffle(rng);
    return GameQuestion(
      prompt: q.prompt,
      options: options,
      correctIndex: options.indexOf(correct),
      song: q.song,
      autoplay: q.autoplay,
      showCover: q.showCover,
    );
  }

  // ------------------------------------------------------------------ fuentes

  /// Populares de ahora + de hasta 2 de tus géneros + una década al azar.
  static Future<List<SharedSong>> _realSongs(
      SpotifyApi api, List<String> favoriteGenres, Random rng) async {
    final mine = favoriteGenres
        .map(MusicCatalog.genreNamed)
        .whereType<MusicGenre>()
        .toList()
      ..shuffle(rng);
    final songs = <SharedSong>[];
    void addAll(List<SharedSong> list) {
      for (final s in list) {
        if (!songs.contains(s)) songs.add(s);
      }
    }

    addAll(await api.trendingTracks(limit: 30));
    for (final g in mine.take(2)) {
      addAll(await api.trendingTracks(genre: g, limit: 20));
    }
    // Variación: una década distinta en cada partida.
    final d = decades[rng.nextInt(decades.length - 1)]; // sin la década actual
    try {
      addAll(await api.tracksBetween(d, d + 9,
          genre: mine.isEmpty ? null : mine.first, limit: 10));
    } on MusicApiException {
      // Sin la década se juega igual.
    }
    return songs;
  }

  /// Canciones de varias décadas (para "¿En qué año salió?").
  static Future<List<SharedSong>> _decadeSongs(
      SpotifyApi api, List<String> favoriteGenres, Random rng) async {
    final mine = favoriteGenres.map(MusicCatalog.genreNamed).whereType<MusicGenre>().toList();
    final out = <SharedSong>[];
    for (final d in decades) {
      // A veces de tus géneros, a veces de todos: así cambia cada partida.
      final genre = mine.isNotEmpty && rng.nextBool() ? mine[rng.nextInt(mine.length)] : null;
      try {
        final list = await api.tracksBetween(d, min(d + 9, DateTime.now().year),
            genre: genre, limit: 10);
        out.addAll(list.where((s) => s.year != null && !out.contains(s)));
      } on MusicApiException {
        // Se sigue con las demás décadas.
      }
    }
    if (out.isEmpty) throw MusicApiException('Spotify no respondió. Inténtalo de nuevo');
    return out;
  }

  /// Canciones de unos cuantos artistas del montón (para "El intruso").
  static Future<Map<String, List<SharedSong>>> _artistGroups(
      SpotifyApi api, List<SharedSong> pool, Random rng) async {
    final artists = pool.map((s) => s.artist).toSet().toList()..shuffle(rng);
    final groups = <String, List<SharedSong>>{};
    for (final a in artists.take(8)) {
      try {
        final songs = (await api.tracksByArtist(a, limit: 10))
            .where((s) => s.artist.toLowerCase() == a.toLowerCase())
            .toList();
        if (songs.length >= 3) groups[a] = songs;
      } on MusicApiException {
        // Se salta ese artista.
      }
    }
    return groups;
  }

  // -------------------------------------------------------------- generadores

  /// Opciones: la correcta + 3 distintas, en orden aleatorio.
  static GameQuestion? _withOptions({
    required String prompt,
    required String answer,
    required List<String> candidates,
    required Random rng,
    SharedSong? song,
    bool autoplay = false,
    bool showCover = false,
  }) {
    final seen = {answer.toLowerCase()};
    final wrong = <String>[];
    for (final c in [...candidates]..shuffle(rng)) {
      if (wrong.length == 3) break;
      if (seen.add(c.toLowerCase())) wrong.add(c);
    }
    if (wrong.length < 3) return null;
    final options = [answer, ...wrong]..shuffle(rng);
    return GameQuestion(
      prompt: prompt,
      options: options,
      correctIndex: options.indexOf(answer),
      song: song,
      autoplay: autoplay,
      showCover: showCover,
    );
  }

  /// "Adivina la canción": suena la muestra y eliges el título.
  static List<GameQuestion> guessSong(List<SharedSong> pool, Random rng) {
    final playable = pool.where((s) => s.previewUrl != null).toList()..shuffle(rng);
    final titles = pool.map((s) => cleanTitle(s.title)).toList();
    return [
      for (final s in playable.take(questionsPerGame))
        if (_withOptions(
          prompt: '¿Qué canción está sonando?',
          answer: cleanTitle(s.title),
          candidates: titles,
          rng: rng,
          song: s,
          autoplay: true,
        )
            case final q?)
          q,
    ];
  }

  /// "Adivina el artista": suena la muestra y eliges quién canta.
  static List<GameQuestion> guessArtist(List<SharedSong> pool, Random rng) {
    final playable = pool.where((s) => s.previewUrl != null).toList()..shuffle(rng);
    final artists = pool.map((s) => s.artist).toList();
    return [
      for (final s in playable.take(questionsPerGame))
        if (_withOptions(
          prompt: '¿Quién canta esta canción?',
          answer: s.artist,
          candidates: artists,
          rng: rng,
          song: s,
          autoplay: true,
        )
            case final q?)
          q,
    ];
  }

  /// "Completa el título": falta una palabra de un título real.
  static List<GameQuestion> completeTitle(List<SharedSong> pool, Random rng) {
    final shuffled = [...pool]..shuffle(rng);
    final allWords = <String>[
      for (final s in pool) ..._words(cleanTitle(s.title)),
    ];
    final out = <GameQuestion>[];
    for (final s in shuffled) {
      if (out.length == questionsPerGame) break;
      final title = cleanTitle(s.title);
      final parts = title.split(' ');
      if (parts.length < 2) continue;
      final options = [
        for (var i = 0; i < parts.length; i++)
          if (_bare(parts[i]).length >= 3) i,
      ];
      if (options.isEmpty) continue;
      final index = options[rng.nextInt(options.length)];
      final answer = _bare(parts[index]);
      final shown = [
        for (var i = 0; i < parts.length; i++)
          i == index ? parts[i].replaceFirst(answer, '___') : parts[i],
      ].join(' ');
      final q = _withOptions(
        prompt: '$shown\n— ${s.artist}',
        answer: answer,
        candidates: allWords,
        rng: rng,
        song: s,
      );
      if (q != null) out.add(q);
    }
    return out;
  }

  /// "¿Quién canta…?": te damos el título, eliges el artista.
  static List<GameQuestion> whoSings(List<SharedSong> pool, Random rng) {
    final shuffled = [...pool]..shuffle(rng);
    final artists = pool.map((s) => s.artist).toList();
    return [
      for (final s in shuffled.take(questionsPerGame))
        if (_withOptions(
          prompt: '¿Quién canta "${cleanTitle(s.title)}"?',
          answer: s.artist,
          candidates: artists,
          rng: rng,
          song: s,
        )
            case final q?)
          q,
    ];
  }

  /// "Por la portada": ves la portada del álbum y eliges la canción.
  static List<GameQuestion> coverGuess(List<SharedSong> pool, Random rng) {
    final withCover = pool.where((s) => s.coverUrl != null).toList()..shuffle(rng);
    final usedCovers = <String>{};
    final out = <GameQuestion>[];
    for (final s in withCover) {
      if (out.length == questionsPerGame) break;
      if (!usedCovers.add(s.coverUrl!)) continue; // una pregunta por portada
      // Las opciones falsas son de OTROS álbumes, para que no haya dos correctas.
      final others = [
        for (final o in pool)
          if (o.coverUrl != s.coverUrl) cleanTitle(o.title),
      ];
      final q = _withOptions(
        prompt: '¿De qué canción es esta portada?',
        answer: cleanTitle(s.title),
        candidates: others,
        rng: rng,
        song: s,
        showCover: true,
      );
      if (q != null) out.add(q);
    }
    return out;
  }

  /// "¿En qué año salió?": eliges el año correcto.
  static List<GameQuestion> releaseYear(List<SharedSong> pool, Random rng) {
    final thisYear = DateTime.now().year;
    final dated = pool.where((s) => s.year != null && s.year! >= 1950).toList()..shuffle(rng);
    final out = <GameQuestion>[];
    for (final s in dated) {
      if (out.length == questionsPerGame) break;
      final y = s.year!;
      final near = <int>{};
      for (final d in [...[-1, 1, -2, 2, -3, 3, -5, 5, -8, 8]]..shuffle(rng)) {
        final c = y + d;
        if (c >= 1950 && c <= thisYear) near.add(c);
        if (near.length == 3) break;
      }
      final q = _withOptions(
        prompt: '¿En qué año salió "${cleanTitle(s.title)}" de ${s.artist}?',
        answer: '$y',
        candidates: [for (final n in near) '$n'],
        rng: rng,
        song: s,
      );
      if (q != null) out.add(q);
    }
    return out;
  }

  /// "El intruso": tres canciones son del artista y una no.
  static List<GameQuestion> intruder(
      Map<String, List<SharedSong>> groups, List<SharedSong> pool, Random rng) {
    final out = <GameQuestion>[];
    for (final entry in groups.entries) {
      final artist = entry.key;
      final own = <String>{for (final s in entry.value) cleanTitle(s.title)}.toList()
        ..shuffle(rng);
      final strangers = pool
          .where((s) => s.artist.toLowerCase() != artist.toLowerCase())
          .toList()
        ..shuffle(rng);
      if (own.length < 3 || strangers.isEmpty) continue;
      final odd = strangers.first;
      final oddTitle = cleanTitle(odd.title);
      if (own.take(3).any((t) => t.toLowerCase() == oddTitle.toLowerCase())) continue;
      final options = [...own.take(3), oddTitle]..shuffle(rng);
      out.add(GameQuestion(
        prompt: '¿Cuál de estas canciones NO es de $artist?',
        options: options,
        correctIndex: options.indexOf(oddTitle),
        song: odd,
      ));
    }
    return out;
  }

  /// Toma preguntas de varios modos, repartidas.
  static List<GameQuestion> _mixOf(List<List<GameQuestion>> sources, Random rng) {
    final lists = [for (final s in sources) [...s]..shuffle(rng)]
      ..removeWhere((l) => l.isEmpty);
    final out = <GameQuestion>[];
    var i = 0;
    while (out.length < questionsPerGame && lists.isNotEmpty) {
      final l = lists[i % lists.length];
      out.add(l.removeAt(0));
      if (l.isEmpty) lists.remove(l);
      i++;
    }
    return out;
  }

  // ------------------------------------------------------------- utilidades

  /// Quita "(feat. …)", "[Remix]" y " - En vivo" para que el juego sea justo.
  static String cleanTitle(String title) {
    var t = title.replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '');
    final dash = t.indexOf(' - ');
    if (dash > 0) t = t.substring(0, dash);
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.isEmpty ? title.trim() : t;
  }

  /// La palabra sin signos (¡, !, ¿, ?, comas, comillas…).
  static String _bare(String word) =>
      word.replaceAll(RegExp(r'''[^\p{L}\p{N}']''', unicode: true), '');

  static Iterable<String> _words(String title) =>
      title.split(' ').map(_bare).where((w) => w.length >= 3);
}
