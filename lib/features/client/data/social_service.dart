import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../auth/domain/entities/app_user.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../domain/entities/client_entities.dart';

/// Acceso a Supabase para perfil musical, Descubrir, conexiones y chat.
///
/// Toda la seguridad vive en el servidor (RLS y funciones RPC de
/// `supabase/social.sql`): aquí solo se llaman y se convierten los datos.
class SocialService {
  SocialService(this._client);

  final sb.SupabaseClient _client;

  String? get myId => _client.auth.currentUser?.id;

  // ------------------------------------------------------------ utilidades

  /// Convierte un error del servidor en un mensaje claro en español.
  static String friendlyError(Object e) {
    if (e is sb.PostgrestException) {
      if (e.code == '23505') return 'Ese nombre de usuario ya está en uso';
      if (e.code == '23514') return 'Revisa los datos: alguno no es válido';
      if (e.code == 'P0001' && e.message.isNotEmpty) return e.message;
      if (e.code == '42501') {
        return 'Sin permiso en el servidor. ¿Ejecutaste supabase/social.sql y fix_grants.sql?';
      }
      if (e.code == 'PGRST202' || e.code == '42883') {
        return 'Falta una función en la base. Ejecuta los archivos de la carpeta supabase (ver SUPABASE.md)';
      }
      if (e.code == '42P10') {
        return 'A la base le faltan reglas de "no repetir". Ejecuta supabase/arreglar_restricciones.sql (ver SUPABASE.md)';
      }
      if (e.code == 'PGRST203') {
        return 'Hay funciones repetidas en la base. Ejecuta supabase/arreglar_duplicados.sql (ver SUPABASE.md)';
      }
      if (e.code == 'PGRST301') {
        return 'Tu sesión venció. Cierra sesión y vuelve a entrar';
      }
      // Cualquier otro error del servidor: se muestra tal cual para poder
      // saber qué pasó (antes solo decía "No se pudo completar").
      return 'Error del servidor (${e.code ?? 'sin código'}): ${e.message}';
    }
    final text = '$e';
    if (text.contains('SocketException') || text.contains('ClientException')) {
      return 'Sin conexión a internet. Inténtalo de nuevo';
    }
    return 'No se pudo completar: $text';
  }

  static GameType? _gameFromDb(Object? v) => GameType.fromDb(v);

  static const Map<GameDifficulty, String> _diffToDb = {
    GameDifficulty.easy: 'facil',
    GameDifficulty.medium: 'media',
    GameDifficulty.hard: 'dificil',
  };

  static GameDifficulty _diffFromDb(Object? v) {
    for (final e in _diffToDb.entries) {
      if (e.value == v) return e.key;
    }
    return GameDifficulty.medium;
  }

  static List<String> _strings(Object? v) =>
      v is List ? v.map((e) => '$e').toList() : <String>[];

  /// Canciones reales guardadas en el servidor (título, artista, id de
  /// Spotify, ISRC y portada).
  static List<SharedSong> _songs(Object? v) => v is List
      ? [
          for (final e in v)
            if (e is Map) SharedSong.fromJson(Map<String, dynamic>.from(e)),
        ]
      : <SharedSong>[];

  // ---------------------------------------------------------------- perfil

  Future<MusicProfile?> loadMyProfile(AppUser user) async {
    final res = await _client.rpc('my_music_profile');
    if (res is! Map) return null;
    return MusicProfile(
      username: '${res['username'] ?? ''}',
      age: user.ageAt(DateTime.now()) ?? 18,
      city: '${res['city'] ?? ''}',
      bio: '${res['bio'] ?? ''}',
      genres: _strings(res['genres']),
      artists: _strings(res['artists']),
      songs: _songs(res['songs']),
      favoriteGames: [
        for (final g in _strings(res['games']))
          if (_gameFromDb(g) != null) _gameFromDb(g)!,
      ],
      difficulty: _diffFromDb(res['difficulty']),
      musicService: null,
      setupDone: res['configured'] == true,
    );
  }

  /// Guarda el perfil. [username] solo se envía si cambió.
  Future<void> saveMyProfile(
    MusicProfile p, {
    String? username,
    required bool complete,
  }) async {
    await _client.rpc('save_music_profile', params: {
      'p_username': username,
      'p_city': p.city,
      'p_bio': p.bio,
      'p_difficulty': _diffToDb[p.difficulty],
      'p_genres': p.genres,
      'p_artists': p.artists,
      'p_songs': [for (final s in p.songs) s.toJson()],
      'p_games': [for (final g in p.favoriteGames) g.dbName],
      'p_complete': complete,
    });
  }

  // ------------------------------------------------------------- descubrir

  Future<List<MusicMatch>> discover() async {
    final rows = await _client.rpc('discover_candidates', params: {
      'p_age_min': 18,
      'p_age_max': 99,
      'p_max_km': 100000,
    });
    return [
      for (final r in (rows as List).whereType<Map>())
        MusicMatch(
          id: '${r['user_id']}',
          name: '${r['name']}',
          age: r['age'] is int ? r['age'] as int : 0,
          compatibility: r['compatibility'] is int ? r['compatibility'] as int : 0,
          bio: '${r['bio'] ?? ''}',
          sharedTags: [
            ..._strings(r['shared_genres']),
            ..._strings(r['shared_artists']),
          ],
          sharedSongs: _songs(r['shared_songs']),
          distanceKm: r['distance_km'] is int ? r['distance_km'] as int : 0,
          username: r['username'] as String?,
        ),
    ];
  }

  /// "Me gusta" (true) o "Pasar" (false). Devuelve 'conectados' si hubo
  /// conexión mutua, o 'registrado'.
  Future<String> react(String toUser, {required bool like}) async {
    final res = await _client.rpc('react', params: {
      'p_to': toUser,
      'p_kind': like ? 'me_gusta' : 'descartar',
    });
    return '$res';
  }

  // ------------------------------------------------------------ conexiones

  /// Conexiones aceptadas (con conversación), la más reciente primero.
  Future<List<MusicMatch>> myConnections() async {
    final rows = await _client.rpc('my_connections');
    return [
      for (final r in (rows as List).whereType<Map>())
        if (r['status'] == 'aceptada' && r['conversation_id'] != null)
          MusicMatch(
            id: '${r['other_id']}',
            name: '${r['other_name']}',
            age: r['other_age'] is int ? r['other_age'] as int : 0,
            compatibility:
                r['compatibility'] is int ? r['compatibility'] as int : 0,
            bio: '${r['other_bio'] ?? ''}',
            sharedTags: _strings(r['shared_genres']),
            username: r['other_username'] as String?,
            conversationId: '${r['conversation_id']}',
            lastText: r['last_body'] as String?,
            lastSong: r['last_song_title'] != null
                ? SharedSong(title: '${r['last_song_title']}', artist: '')
                : null,
            unread: r['unread'] is int ? r['unread'] as int : 0,
          ),
    ];
  }

  // ----------------------------------------------------------------- chats

  /// Todos mis chats (conexiones y amigos), sin los que borré.
  Future<List<MusicMatch>> myChats() async {
    final rows = await _client.rpc('my_chats');
    return [
      for (final r in (rows as List).whereType<Map>())
        if (r['conversation_id'] != null)
          MusicMatch(
            id: '${r['other_id']}',
            name: '${r['other_name']}',
            age: r['other_age'] is int ? r['other_age'] as int : 0,
            compatibility:
                r['compatibility'] is int ? r['compatibility'] as int : 0,
            bio: '${r['other_bio'] ?? ''}',
            sharedTags: _strings(r['shared_genres']),
            username: r['other_username'] as String?,
            conversationId: '${r['conversation_id']}',
            lastText: r['last_body'] as String?,
            lastSong: r['last_song_title'] != null
                ? SharedSong(title: '${r['last_song_title']}', artist: '')
                : null,
            unread: r['unread'] is int ? r['unread'] as int : 0,
            isFriend: r['kind'] == 'amistad',
          ),
    ];
  }

  /// Abre (o crea) el chat con un amigo y devuelve el id de la conversación.
  Future<String> openFriendConversation(String friendId) async {
    final res = await _client
        .rpc('open_friend_conversation', params: {'p_friend': friendId});
    return '$res';
  }

  /// Borra la conversación solo para mí.
  Future<void> deleteConversation(String conversationId) => _client
      .rpc('delete_conversation', params: {'p_conversation': conversationId});

  // ------------------------------------------------------------------ chat

  Future<List<ChatMessage>> messages(String conversationId) async {
    final rows = await _client
        .rpc('get_messages', params: {'p_conversation': conversationId});
    final me = myId;
    return [
      for (final r in (rows as List).whereType<Map>())
        ChatMessage(
          id: '${r['id']}',
          fromMe: '${r['sender_id']}' == me,
          sentAt: DateTime.tryParse('${r['sent_at']}')?.toLocal() ??
              DateTime.now(),
          text: '${r['body'] ?? ''}',
          song: r['song_title'] != null
              ? SharedSong(
                  title: '${r['song_title']}',
                  artist: '${r['song_artist'] ?? ''}',
                  id: r['song_external_id'] as String?,
                  isrc: r['song_isrc'] as String?,
                  coverUrl: r['song_cover'] as String?,
                )
              : null,
        ),
    ];
  }

  Future<void> sendText(String conversationId, String text) =>
      _client.rpc('send_message', params: {
        'p_conversation': conversationId,
        'p_body': text,
      });

  /// Envía una canción real: el servidor la añade al catálogo si aún no
  /// estaba (ver `supabase/musica_real.sql`).
  Future<void> sendSong(String conversationId, SharedSong song) =>
      _client.rpc('send_song', params: {
        'p_conversation': conversationId,
        'p_song': song.toJson(),
      });

  Future<void> markRead(String conversationId) =>
      _client.rpc('mark_read', params: {'p_conversation': conversationId});

  // ----------------------------------------------------------- tiempo real

  /// Avisa cuando llega un mensaje nuevo a cualquiera de MIS conversaciones
  /// (el servidor solo envía los que las políticas RLS permiten ver).
  sb.RealtimeChannel subscribeMessages(void Function(String conversationId) onInsert) {
    return _client
        .channel('spectrum-messages')
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) {
            final id = payload.newRecord['conversation_id'];
            if (id != null) onInsert('$id');
          },
        )
        .subscribe();
  }

  /// Avisa cuando se crea o cambia una de mis conexiones.
  sb.RealtimeChannel subscribeConnections(void Function() onChange) {
    return _client
        .channel('spectrum-connections')
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'connections',
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  Future<void> unsubscribe(sb.RealtimeChannel? channel) async {
    if (channel != null) await _client.removeChannel(channel);
  }
}
