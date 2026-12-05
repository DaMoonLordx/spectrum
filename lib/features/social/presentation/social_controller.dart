import 'package:flutter/foundation.dart';

import '../../client/data/social_service.dart';
import '../../client/domain/entities/client_entities.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../data/friends_service.dart';
import '../domain/social_entities.dart';

/// Error con un mensaje listo para mostrar.
class SocialActionException implements Exception {
  SocialActionException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Amigos, puntos de temporada, monedas y premios de la persona con sesión.
/// Solo funciona con Supabase (necesita a otras personas reales).
class SocialController extends ChangeNotifier {
  SocialController({FriendsService? remote}) : _remote = remote;

  final FriendsService? _remote;
  String? _userId;

  GameStatus? _status;
  List<FriendEntry> _friends = [];
  List<SeasonReward> _unseenRewards = [];
  bool _loadingFriends = false;

  /// false = la app corre sin Supabase.
  bool get isAvailable => _remote != null;
  bool get isActive => _remote != null && _userId != null;

  GameStatus? get status => _status;
  bool get loadingFriends => _loadingFriends;

  List<FriendEntry> get friends =>
      _friends.where((f) => f.status == 'amigo').toList();
  List<FriendEntry> get incoming =>
      _friends.where((f) => f.status == 'recibida').toList();
  List<FriendEntry> get outgoing =>
      _friends.where((f) => f.status == 'enviada').toList();

  /// Premios nuevos que aún no se le mostraron a la persona.
  List<SeasonReward> takeUnseenRewards() {
    final list = _unseenRewards;
    _unseenRewards = [];
    return list;
  }

  bool get hasUnseenRewards => _unseenRewards.isNotEmpty;

  /// Solo los clientes participan en amigos y ranking.
  void bind(String? userId) {
    _userId = userId;
    _status = null;
    _friends = [];
    _unseenRewards = [];
    notifyListeners();
    if (isActive) refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([claimRewards(), refreshFriends()]);
  }

  Future<T> _run<T>(Future<T> Function(FriendsService r) call) async {
    final remote = _remote;
    if (remote == null || _userId == null) {
      throw SocialActionException(
          'Conecta Supabase para usar amigos, ranking y recompensas (ver SUPABASE.md)');
    }
    try {
      return await call(remote);
    } catch (e) {
      debugPrint('Social: $e');
      throw SocialActionException(SocialService.friendlyError(e));
    }
  }

  Future<void> refreshStatus() async {
    if (!isActive) return;
    try {
      _status = await _run((r) => r.status());
      notifyListeners();
    } on SocialActionException {
      // Se reintenta en la próxima visita.
    }
  }

  /// Entrega los premios de temporadas terminadas y actualiza las monedas.
  Future<void> claimRewards() async {
    if (!isActive) return;
    try {
      final won = await _run((r) => r.claimRewards());
      if (won.isNotEmpty) _unseenRewards = [..._unseenRewards, ...won];
    } on SocialActionException {
      // Sin conexión: se intentará después.
    }
    await refreshStatus();
  }

  Future<void> refreshFriends() async {
    if (!isActive) return;
    _loadingFriends = true;
    notifyListeners();
    try {
      _friends = await _run((r) => r.myFriends());
    } on SocialActionException {
      // Se conserva la lista anterior.
    }
    _loadingFriends = false;
    notifyListeners();
  }

  /// Guarda la partida en el servidor (suma a la temporada y al total).
  /// Devuelve null si no se pudo (se muestra el motivo en [lastScoreError]).
  String? lastScoreError;
  Future<GameStatus?> submitScore(GameType game, int points, int correct,
      GameDifficulty difficulty,
      {List<String> correctIds = const []}) async {
    if (!isActive) return null;
    lastScoreError = null;
    try {
      _status = await _run((r) =>
          r.submitScore(game, points, correct, difficulty, correctIds: correctIds));
      notifyListeners();
      return _status;
    } on SocialActionException catch (e) {
      lastScoreError = e.message;
      return null;
    }
  }

  Future<List<LeaderboardEntry>> leaderboard(String scope) =>
      _run((r) => r.leaderboard(scope));

  Future<List<FriendEntry>> search(String query) => _run((r) => r.search(query));

  Future<String> sendRequest(String userId) async {
    final res = await _run((r) => r.sendRequest(userId));
    await refreshFriends();
    return res;
  }

  Future<void> respond(String userId, {required bool accept}) async {
    await _run((r) => r.respond(userId, accept: accept));
    await refreshFriends();
  }

  Future<void> remove(String userId) async {
    await _run((r) => r.remove(userId));
    await refreshFriends();
  }

  Future<PersonProfile> personProfile(String userId) =>
      _run((r) => r.personProfile(userId));

  Future<List<ShopItem>> shop() => _run((r) => r.shop());

  Future<void> redeem(String code) async {
    _status = await _run((r) => r.redeem(code));
    notifyListeners();
  }

  Future<void> equip(String code) async {
    _status = await _run((r) => r.equip(code));
    notifyListeners();
  }

  Future<List<Coincidence>> coincidences() => _run((r) => r.coincidences());

  /// Se llama cada vez que suena una canción con ▶ (para Coincidencias).
  void recordListen(SharedSong song) {
    final remote = _remote;
    if (remote == null || _userId == null) return;
    remote.recordListen(song).catchError((Object e) {
      debugPrint('No se registró la escucha: $e');
    });
  }

  // ----------------------------------------- escuchando ahora + historial

  /// Lo que escucha [userId]; null si la app corre sin Supabase.
  Future<ListeningInfo?> listeningOf(String userId, {int limit = 30}) async =>
      _remote?.listeningOf(userId, limit: limit);

  Future<void> setListeningShare(bool on) async {
    try {
      await _remote?.setListeningShare(on);
    } catch (e) {
      debugPrint('No se pudo cambiar la privacidad: $e');
      throw SocialActionException(SocialService.friendlyError(e));
    }
  }

  // ---------------------------------------------------------------- feed

  /// Avisa a las pantallas con feed que deben recargarse (nueva publicación,
  /// bloqueo, etc.).
  int feedVersion = 0;
  void _bumpFeed() {
    feedVersion++;
    notifyListeners();
  }

  /// Pide a las pantallas con feed que se recarguen.
  void reloadFeed() => _bumpFeed();

  Future<List<FeedPost>> feed({DateTime? before}) =>
      _run((r) => r.feed(before: before));

  Future<void> createPost(String body, SharedSong? song) async {
    await _run((r) => r.createPost(body, song));
    _bumpFeed();
  }

  Future<void> deletePost(String id) async {
    await _run((r) => r.deletePost(id));
    _bumpFeed();
  }

  Future<({bool liked, int likes})> toggleLike(String id) =>
      _run((r) => r.toggleLike(id));

  // ------------------------------------------------ reportes y bloqueos

  Future<void> reportPost(String id, String reason) =>
      _run((r) => r.reportPost(id, reason));

  Future<void> reportUser(String userId, String reason, {String? title}) =>
      _run((r) => r.reportUser(userId, title ?? 'Reporte de usuario', reason));

  Future<void> blockUser(String userId, {String? reason}) async {
    await _run((r) => r.blockUser(userId, reason: reason));
    await refreshFriends();
    _bumpFeed();
  }

  Future<void> unblockUser(String userId) async {
    await _run((r) => r.unblockUser(userId));
    await refreshFriends();
    _bumpFeed();
  }

  Future<List<BlockedPerson>> myBlocks() => _run((r) => r.myBlocks());

  // --------------------------------------------------------- comentarios

  Future<List<PostComment>> comments(String postId) => _run((r) => r.comments(postId));

  Future<int> addComment(String postId, String body) =>
      _run((r) => r.addComment(postId, body));

  Future<void> deleteComment(String id) => _run((r) => r.deleteComment(id));

  Future<void> reportComment(String id, String reason) =>
      _run((r) => r.reportComment(id, reason));

  Future<List<ReceivedSong>> receivedSongs({int limit = 3}) =>
      _run((r) => r.receivedSongs(limit: limit));
}
