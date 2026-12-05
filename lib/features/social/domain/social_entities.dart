import 'package:flutter/material.dart';

import '../../dashboard/domain/entities/dashboard_entities.dart';

int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
String? _str(Object? v) => (v == null || '$v'.isEmpty) ? null : '$v';

/// Rango según los puntos acumulados en TODAS las partidas.
enum PlayerRank {
  bronce('Bronce', '🥉', 0, Color(0xFFCD7F32)),
  plata('Plata', '🥈', 3000, Color(0xFFB8C2CC)),
  oro('Oro', '🥇', 8000, Color(0xFFF59E0B)),
  platino('Platino', '💠', 15000, Color(0xFF22D3EE)),
  diamante('Diamante', '💎', 30000, Color(0xFF8B5CF6)),
  leyenda('Leyenda', '🌟', 60000, Color(0xFFF472B6));

  const PlayerRank(this.label, this.emoji, this.minPoints, this.color);

  final String label;
  final String emoji;
  final int minPoints;
  final Color color;

  static PlayerRank forPoints(int points) {
    var rank = PlayerRank.bronce;
    for (final r in PlayerRank.values) {
      if (points >= r.minPoints) rank = r;
    }
    return rank;
  }

  /// El siguiente rango, o null si ya es el más alto.
  PlayerRank? get next =>
      index + 1 < PlayerRank.values.length ? PlayerRank.values[index + 1] : null;
}

/// Hex "#RRGGBB" → Color (para los marcos de la tienda).
Color? colorFromHex(String? hex) {
  if (hex == null || !hex.startsWith('#') || hex.length != 7) return null;
  final v = int.tryParse(hex.substring(1), radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

/// Puntos, monedas y temporada de la persona con sesión.
class GameStatus {
  const GameStatus({
    required this.season,
    required this.seasonEndsAt,
    required this.seasonPoints,
    required this.totalPoints,
    required this.gamesPlayed,
    required this.coins,
    this.frame,
    this.badge,
    this.awarded,
    this.requested,
    this.repeated = 0,
    this.capped = false,
  });

  final int season;
  final DateTime seasonEndsAt;
  final int seasonPoints;
  final int totalPoints;
  final int gamesPlayed;
  final int coins;

  /// Color del marco puesto (#RRGGBB) y emoji de la insignia puesta.
  final String? frame;
  final String? badge;

  /// Solo tras guardar una partida: puntos que de verdad se sumaron, los que
  /// se pedían, cuántas respuestas eran repetidas (no suman) y si se llegó al
  /// tope diario.
  final int? awarded;
  final int? requested;
  final int repeated;
  final bool capped;

  PlayerRank get rank => PlayerRank.forPoints(totalPoints);

  factory GameStatus.fromJson(Map<String, dynamic> j) => GameStatus(
        season: _int(j['season']),
        seasonEndsAt:
            DateTime.tryParse('${j['season_ends_at']}')?.toLocal() ?? DateTime.now(),
        seasonPoints: _int(j['season_points']),
        totalPoints: _int(j['total_points']),
        gamesPlayed: _int(j['games_played']),
        coins: _int(j['coins']),
        frame: _str(j['frame']),
        badge: _str(j['badge']),
        awarded: j['awarded'] == null ? null : _int(j['awarded']),
        requested: j['requested'] == null ? null : _int(j['requested']),
        repeated: _int(j['repeated']),
        capped: j['capped'] == true,
      );
}

/// Amigo o solicitud de amistad.
class FriendEntry {
  const FriendEntry({
    required this.id,
    required this.name,
    required this.username,
    required this.status,
    this.seasonPoints = 0,
    this.totalPoints = 0,
    this.frame,
    this.badge,
  });

  final String id;
  final String name;
  final String username;

  /// 'amigo', 'recibida' (te la enviaron), 'enviada' (la enviaste) o 'ninguno'.
  final String status;
  final int seasonPoints;
  final int totalPoints;
  final String? frame;
  final String? badge;

  PlayerRank get rank => PlayerRank.forPoints(totalPoints);

  factory FriendEntry.fromJson(Map<String, dynamic> j) => FriendEntry(
        id: '${j['user_id']}',
        name: '${j['name'] ?? ''}',
        username: '${j['username'] ?? ''}',
        status: '${j['status'] ?? 'ninguno'}',
        seasonPoints: _int(j['season_points']),
        totalPoints: _int(j['total_points']),
        frame: _str(j['frame']),
        badge: _str(j['badge']),
      );
}

/// Fila del ranking de la temporada.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.id,
    required this.name,
    required this.username,
    required this.seasonPoints,
    required this.totalPoints,
    required this.isMe,
    required this.position,
    this.frame,
    this.badge,
  });

  final String id;
  final String name;
  final String username;
  final int seasonPoints;
  final int totalPoints;
  final bool isMe;
  final int position;
  final String? frame;
  final String? badge;

  PlayerRank get rank => PlayerRank.forPoints(totalPoints);

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
        id: '${j['user_id']}',
        name: '${j['name'] ?? ''}',
        username: '${j['username'] ?? ''}',
        seasonPoints: _int(j['season_points']),
        totalPoints: _int(j['total_points']),
        isMe: j['is_me'] == true,
        position: _int(j['rank_position']),
        frame: _str(j['frame']),
        badge: _str(j['badge']),
      );
}

/// Premio de una temporada terminada.
class SeasonReward {
  const SeasonReward({
    required this.position,
    required this.participants,
    required this.points,
    required this.coins,
    required this.endedAt,
  });

  final int position;
  final int participants;
  final int points;
  final int coins;
  final DateTime endedAt;

  factory SeasonReward.fromJson(Map<String, dynamic> j) => SeasonReward(
        position: _int(j['position']),
        participants: _int(j['participants']),
        points: _int(j['points']),
        coins: _int(j['coins']),
        endedAt: DateTime.tryParse('${j['ended_at']}')?.toLocal() ?? DateTime.now(),
      );
}

/// Artículo de la tienda (marco o insignia).
class ShopItem {
  const ShopItem({
    required this.code,
    required this.kind,
    required this.name,
    required this.description,
    required this.price,
    required this.value,
    required this.owned,
    required this.equipped,
  });

  final String code;

  /// 'marco' o 'insignia'.
  final String kind;
  final String name;
  final String description;
  final int price;

  /// Color "#RRGGBB" (marco) o emoji (insignia).
  final String value;
  final bool owned;
  final bool equipped;

  bool get isFrame => kind == 'marco';

  factory ShopItem.fromJson(Map<String, dynamic> j) => ShopItem(
        code: '${j['code']}',
        kind: '${j['kind']}',
        name: '${j['name'] ?? ''}',
        description: '${j['description'] ?? ''}',
        price: _int(j['price']),
        value: '${j['value'] ?? ''}',
        owned: j['owned'] == true,
        equipped: j['equipped'] == true,
      );
}

/// Algo que tú y un amigo tienen en común.
class Coincidence {
  const Coincidence({
    required this.isSameSong,
    required this.artist,
    required this.friendId,
    required this.friendName,
    required this.friendUsername,
    this.song,
    this.friendSong,
    this.at,
  });

  /// true = escucharon / guardaron la misma canción; false = mismo artista.
  final bool isSameSong;
  final String artist;
  final String friendId;
  final String friendName;
  final String friendUsername;

  /// La canción en común (si [isSameSong]).
  final SharedSong? song;

  /// Una canción de ese artista que escuchó tu amigo (si es "mismo artista").
  final SharedSong? friendSong;
  final DateTime? at;

  factory Coincidence.fromJson(Map<String, dynamic> j) {
    SharedSong? song(Object? v) =>
        v is Map ? SharedSong.fromJson(Map<String, dynamic>.from(v)) : null;
    return Coincidence(
      isSameSong: j['kind'] == 'cancion',
      artist: '${j['artist'] ?? ''}',
      friendId: '${j['friend_id']}',
      friendName: '${j['friend_name'] ?? ''}',
      friendUsername: '${j['friend_username'] ?? ''}',
      song: song(j['song']),
      friendSong: song(j['friend_song']),
      at: DateTime.tryParse('${j['last_at']}')?.toLocal(),
    );
  }
}

/// Perfil de otra persona (amigo o conexión) con su música.
class PersonProfile {
  const PersonProfile({
    required this.id,
    required this.name,
    required this.username,
    required this.city,
    required this.bio,
    required this.compatibility,
    required this.genres,
    required this.artists,
    required this.songs,
    required this.topArtists,
    required this.recent,
    required this.canSeeListening,
    required this.seasonPoints,
    required this.totalPoints,
    required this.friendStatus,
    required this.connected,
    required this.isMe,
    this.age,
    this.frame,
    this.badge,
  });

  final String id;
  final String name;
  final String username;
  final String city;
  final String bio;
  final int? age;
  final int compatibility;
  final List<String> genres;
  final List<String> artists;
  final List<SharedSong> songs;

  /// Artistas que más escucha (de su app de música). Solo amigos/conexiones.
  final List<String> topArtists;

  /// Lo que escuchó últimamente. Solo amigos/conexiones.
  final List<SharedSong> recent;
  final bool canSeeListening;
  final int seasonPoints;
  final int totalPoints;

  /// 'amigo', 'enviada', 'recibida' o 'ninguno'.
  final String friendStatus;
  final bool connected;
  final bool isMe;
  final String? frame;
  final String? badge;

  PlayerRank get rank => PlayerRank.forPoints(totalPoints);

  factory PersonProfile.fromJson(Map<String, dynamic> j) {
    List<String> names(Object? v) => v is List ? [for (final x in v) '$x'] : const [];
    List<SharedSong> songs(Object? v) => v is List
        ? [
            for (final x in v)
              if (x is Map) SharedSong.fromJson(Map<String, dynamic>.from(x)),
          ]
        : const [];
    return PersonProfile(
      id: '${j['user_id']}',
      name: '${j['name'] ?? ''}',
      username: '${j['username'] ?? ''}',
      city: '${j['city'] ?? ''}',
      bio: '${j['bio'] ?? ''}',
      age: j['age'] is int ? j['age'] as int : null,
      compatibility: _int(j['compatibility']),
      genres: names(j['genres']),
      artists: names(j['artists']),
      songs: songs(j['songs']),
      topArtists: names(j['top_artists']),
      recent: songs(j['recent']),
      canSeeListening: j['can_see_listening'] == true,
      seasonPoints: _int(j['season_points']),
      totalPoints: _int(j['total_points']),
      friendStatus: '${j['friend_status'] ?? 'ninguno'}',
      connected: j['connected'] == true,
      isMe: j['is_me'] == true,
      frame: _str(j['frame']),
      badge: _str(j['badge']),
    );
  }
}


/// Una vez que se escuchó una canción (historial).
class ListenEntry {
  const ListenEntry({required this.song, required this.at});

  final SharedSong song;
  final DateTime at;
}

/// La canción que suena ahora mismo.
class NowPlaying {
  const NowPlaying({required this.song, required this.since, required this.updatedAt});

  final SharedSong song;

  /// Desde cuándo suena esta canción.
  final DateTime since;

  /// Última vez que la app de la persona avisó que seguía sonando.
  final DateTime updatedAt;
}

/// Lo que una persona escucha: ahora mismo y su historial.
class ListeningInfo {
  const ListeningInfo({
    required this.visible,
    this.reason,
    this.shared = true,
    this.now,
    this.history = const [],
  });

  /// false si no eres su amigo/conexión o si lo ocultó.
  final bool visible;

  /// Si no es visible: 'no_friend' o 'private'.
  final String? reason;

  /// Si la persona permite que lo vean (para el interruptor de su propio perfil).
  final bool shared;
  final NowPlaying? now;
  final List<ListenEntry> history;

  static DateTime _date(Object? secs) => DateTime.fromMillisecondsSinceEpoch(
      (secs is num ? secs.toInt() : int.tryParse('$secs') ?? 0) * 1000,
      isUtc: true).toLocal();

  factory ListeningInfo.fromJson(Map<String, dynamic> j) {
    final now = j['now'];
    final hist = j['history'];
    return ListeningInfo(
      visible: j['visible'] == true,
      reason: _str(j['reason']),
      shared: j['shared'] != false,
      now: now is Map && now['song'] is Map
          ? NowPlaying(
              song: SharedSong.fromJson(Map<String, dynamic>.from(now['song'] as Map)),
              since: _date(now['since']),
              updatedAt: _date(now['updated']),
            )
          : null,
      history: [
        if (hist is List)
          for (final e in hist.whereType<Map>())
            if (e['song'] is Map)
              ListenEntry(
                song: SharedSong.fromJson(Map<String, dynamic>.from(e['song'] as Map)),
                at: _date(e['at']),
              ),
      ],
    );
  }
}


/// Publicación del feed (un pensamiento, con una canción opcional).
class FeedPost {
  const FeedPost({
    required this.id,
    required this.userId,
    required this.name,
    required this.body,
    required this.createdAt,
    this.song,
    this.likes = 0,
    this.comments = 0,
    this.liked = false,
    this.mine = false,
    this.frame,
    this.badge,
  });

  final String id;
  final String userId;
  final String name;
  final String body;
  final DateTime createdAt;
  final SharedSong? song;
  final int likes;
  final int comments;
  final bool liked;
  final bool mine;
  final String? frame;
  final String? badge;

  FeedPost copyWith({int? likes, bool? liked, int? comments}) => FeedPost(
        id: id,
        userId: userId,
        name: name,
        body: body,
        createdAt: createdAt,
        song: song,
        likes: likes ?? this.likes,
        comments: comments ?? this.comments,
        liked: liked ?? this.liked,
        mine: mine,
        frame: frame,
        badge: badge,
      );

  factory FeedPost.fromJson(Map<String, dynamic> j) {
    final s = j['song'];
    return FeedPost(
      id: '${j['id']}',
      userId: '${j['user_id']}',
      name: '${j['name'] ?? ''}',
      body: '${j['body'] ?? ''}',
      createdAt: DateTime.tryParse('${j['created_at']}')?.toLocal() ?? DateTime.now(),
      song: s is Map ? SharedSong.fromJson(Map<String, dynamic>.from(s)) : null,
      likes: _int(j['likes']),
      comments: _int(j['comments']),
      liked: j['liked'] == true,
      mine: j['mine'] == true,
      frame: _str(j['frame']),
      badge: _str(j['badge']),
    );
  }
}

/// Persona que bloqueaste.
class BlockedPerson {
  const BlockedPerson({required this.userId, required this.name, this.at});

  final String userId;
  final String name;
  final DateTime? at;

  factory BlockedPerson.fromJson(Map<String, dynamic> j) => BlockedPerson(
        userId: '${j['user_id']}',
        name: '${j['name'] ?? ''}',
        at: DateTime.tryParse('${j['blocked_at']}')?.toLocal(),
      );
}

/// Comentario de una publicación del feed.
class PostComment {
  const PostComment({
    required this.id,
    required this.userId,
    required this.name,
    required this.body,
    required this.createdAt,
    this.mine = false,
    this.canDelete = false,
    this.frame,
    this.badge,
  });

  final String id;
  final String userId;
  final String name;
  final String body;
  final DateTime createdAt;
  final bool mine;

  /// Lo puede borrar quien lo escribió o el autor de la publicación.
  final bool canDelete;
  final String? frame;
  final String? badge;

  factory PostComment.fromJson(Map<String, dynamic> j) => PostComment(
        id: '${j['id']}',
        userId: '${j['user_id']}',
        name: '${j['name'] ?? ''}',
        body: '${j['body'] ?? ''}',
        createdAt: DateTime.tryParse('${j['created_at']}')?.toLocal() ?? DateTime.now(),
        mine: j['mine'] == true,
        canDelete: j['can_delete'] == true,
        frame: _str(j['frame']),
        badge: _str(j['badge']),
      );
}

/// Canción que alguien te mandó por chat.
class ReceivedSong {
  const ReceivedSong({required this.song, required this.from, required this.at});

  final SharedSong song;
  final String from;
  final DateTime at;

  factory ReceivedSong.fromJson(Map<String, dynamic> j) => ReceivedSong(
        song: SharedSong.fromJson(j),
        from: '${j['from'] ?? ''}',
        at: DateTime.tryParse('${j['sent_at']}')?.toLocal() ?? DateTime.now(),
      );
}
