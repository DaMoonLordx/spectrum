import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../client/domain/entities/client_entities.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../domain/social_entities.dart';

/// Amigos, puntos, temporadas, tienda y coincidencias en Supabase.
/// Las reglas (puntos, premios, monedas) se aplican en el servidor:
/// ver `supabase/juegos_amigos.sql`.
class FriendsService {
  FriendsService(this._client);

  final sb.SupabaseClient _client;

  static List<Map<String, dynamic>> _rows(Object? res) => res is List
      ? [for (final r in res) if (r is Map) Map<String, dynamic>.from(r)]
      : const [];

  static Map<String, dynamic> _map(Object? res) =>
      res is Map ? Map<String, dynamic>.from(res) : const {};


  static const Map<GameDifficulty, String> _diffToDb = {
    GameDifficulty.easy: 'facil',
    GameDifficulty.medium: 'media',
    GameDifficulty.hard: 'dificil',
  };

  // ------------------------------------------------------------- puntos

  Future<GameStatus> status() async =>
      GameStatus.fromJson(_map(await _client.rpc('game_status')));

  Future<GameStatus> submitScore(
    GameType game,
    int points,
    int correct,
    GameDifficulty difficulty, {
    List<String> correctIds = const [],
  }) async {
    final res = await _client.rpc('submit_game_score', params: {
      'p_game': game.dbName,
      'p_points': points,
      'p_correct': correct,
      'p_difficulty': _diffToDb[difficulty],
      'p_qids': correctIds,
    });
    return GameStatus.fromJson(_map(res));
  }

  /// Premios de temporadas terminadas que aún no se habían entregado.
  Future<List<SeasonReward>> claimRewards() async =>
      [for (final r in _rows(await _client.rpc('claim_season_rewards'))) SeasonReward.fromJson(r)];

  /// [scope]: 'amigos' o 'conexiones'.
  Future<List<LeaderboardEntry>> leaderboard(String scope) async => [
        for (final r in _rows(
            await _client.rpc('leaderboard', params: {'p_scope': scope})))
          LeaderboardEntry.fromJson(r),
      ];

  // ------------------------------------------------------------- amigos

  Future<List<FriendEntry>> myFriends() async =>
      [for (final r in _rows(await _client.rpc('my_friends'))) FriendEntry.fromJson(r)];

  Future<List<FriendEntry>> search(String query) async => [
        for (final r in _rows(
            await _client.rpc('search_people', params: {'p_query': query})))
          FriendEntry.fromJson(r),
      ];

  /// Devuelve 'amigos' (ya son amigos) o 'enviada'.
  Future<String> sendRequest(String userId) async =>
      '${await _client.rpc('send_friend_request', params: {'p_user': userId})}';

  Future<void> respond(String userId, {required bool accept}) =>
      _client.rpc('respond_friend_request',
          params: {'p_user': userId, 'p_accept': accept});

  Future<void> remove(String userId) =>
      _client.rpc('remove_friend', params: {'p_user': userId});

  /// Perfil de otra persona con su música (amigos y conexiones ven más).
  Future<PersonProfile> personProfile(String userId) async => PersonProfile.fromJson(
      _map(await _client.rpc('person_profile', params: {'p_user': userId})));

  // ------------------------------------------------------------- tienda

  Future<List<ShopItem>> shop() async =>
      [for (final r in _rows(await _client.rpc('shop_items'))) ShopItem.fromJson(r)];

  Future<GameStatus> redeem(String code) async => GameStatus.fromJson(
      _map(await _client.rpc('redeem_item', params: {'p_code': code})));

  Future<GameStatus> equip(String code) async => GameStatus.fromJson(
      _map(await _client.rpc('equip_item', params: {'p_code': code})));

  // ------------------------------------------------------ coincidencias

  Future<void> recordListen(SharedSong song) =>
      _client.rpc('record_listen', params: {'p_song': song.toJson()});

  Future<List<Coincidence>> coincidences() async => [
        for (final r in _rows(await _client.rpc('friend_coincidences')))
          Coincidence.fromJson(r),
      ];

  // ------------------------------------------------ app de música (ListenBrainz)

  /// Usuario de ListenBrainz conectado y última sincronización, o null.
  Future<({String username, DateTime? lastSync})?> myLastfm() async {
    final m = _map(await _client.rpc('my_lastfm'));
    final name = m['username'];
    if (name is! String || name.isEmpty) return null;
    return (
      username: name,
      lastSync: DateTime.tryParse('${m['last_sync']}')?.toLocal(),
    );
  }

  Future<void> linkLastfm(String username) =>
      _client.rpc('link_lastfm', params: {'p_username': username});

  Future<void> unlinkLastfm() => _client.rpc('unlink_lastfm');

  /// [tracks]: [{title, artist, plays, last_played, cover}]; [artists]: [{name, plays}].
  Future<void> syncLastfm(
          List<Map<String, dynamic>> tracks, List<Map<String, dynamic>> artists) =>
      _client.rpc('sync_lastfm', params: {'p_tracks': tracks, 'p_artists': artists});

  // ----------------------------------------- escuchando ahora + historial

  /// Avisa qué suena ahora ([song]) o que ya no suena nada (null).
  Future<void> setNowPlaying(SharedSong? song) =>
      _client.rpc('set_now_playing', params: {'p_song': song?.toJson()});

  /// [tracks]: [{...canción, played_at (segundos epoch)}]. Devuelve cuántas son nuevas.
  Future<int> syncListenHistory(List<Map<String, dynamic>> tracks) async {
    if (tracks.isEmpty) return 0;
    final res = await _client.rpc('sync_listen_history', params: {'p_tracks': tracks});
    return res is int ? res : 0;
  }

  /// Lo que escucha [userId] (tú, tus amigos o tus conexiones).
  Future<ListeningInfo> listeningOf(String userId, {int limit = 30}) async =>
      ListeningInfo.fromJson(_map(await _client
          .rpc('listening_of', params: {'p_user': userId, 'p_limit': limit})));

  Future<void> setListeningShare(bool on) =>
      _client.rpc('set_listening_share', params: {'p_on': on});

  // ------------------------------------------------------------ feed

  Future<List<FeedPost>> feed({int limit = 30, DateTime? before}) async {
    final res = await _client.rpc('feed', params: {
      'p_limit': limit,
      'p_before': before?.toUtc().toIso8601String(),
    });
    return [for (final r in _rows(res)) FeedPost.fromJson(r)];
  }

  Future<void> createPost(String body, SharedSong? song) =>
      _client.rpc('create_post', params: {'p_body': body, 'p_song': song?.toJson()});

  Future<void> deletePost(String id) => _client.rpc('delete_post', params: {'p_id': id});

  /// Devuelve (liked, likes) tras alternar el "me gusta".
  Future<({bool liked, int likes})> toggleLike(String id) async {
    final m = _map(await _client.rpc('toggle_post_like', params: {'p_id': id}));
    final likes = m['likes'];
    return (liked: m['liked'] == true, likes: likes is num ? likes.toInt() : 0);
  }

  // ----------------------------------------------- reportes y bloqueos

  Future<void> reportPost(String id, String reason) =>
      _client.rpc('report_post', params: {'p_id': id, 'p_reason': reason});

  Future<void> reportUser(String userId, String title, String reason) => _client.rpc(
      'submit_report', params: {'p_user': userId, 'p_title': title, 'p_reason': reason});

  Future<void> blockUser(String userId, {String? reason}) =>
      _client.rpc('block_user', params: {'p_user': userId, 'p_reason': reason});

  Future<void> unblockUser(String userId) =>
      _client.rpc('unblock_user', params: {'p_user': userId});

  Future<List<BlockedPerson>> myBlocks() async => [
        for (final r in _rows(await _client.rpc('my_blocks'))) BlockedPerson.fromJson(r),
      ];

  // ------------------------------------------------------- comentarios

  Future<List<PostComment>> comments(String postId) async => [
        for (final r in _rows(await _client.rpc('post_comments', params: {'p_post': postId})))
          PostComment.fromJson(r),
      ];

  /// Devuelve cuántos comentarios tiene ahora la publicación.
  Future<int> addComment(String postId, String body) async {
    final m = _map(await _client.rpc('add_comment', params: {'p_post': postId, 'p_body': body}));
    final n = m['comments'];
    return n is num ? n.toInt() : 0;
  }

  Future<void> deleteComment(String id) =>
      _client.rpc('delete_comment', params: {'p_id': id});

  Future<void> reportComment(String id, String reason) =>
      _client.rpc('report_comment', params: {'p_id': id, 'p_reason': reason});

  // ------------------------------------------------- canciones recibidas

  Future<List<ReceivedSong>> receivedSongs({int limit = 3}) async => [
        for (final r in _rows(await _client.rpc('received_songs', params: {'p_limit': limit})))
          ReceivedSong.fromJson(r),
      ];
}
