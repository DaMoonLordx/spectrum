import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../data/social_service.dart';
import '../../domain/entities/client_entities.dart';

/// Error con un mensaje listo para mostrar a la persona.
class ChatException implements Exception {
  ChatException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Conversaciones por cuenta.
///
/// Con Supabase (modo real) los mensajes viajan por el servidor y llegan en
/// tiempo real. Sin él se guardan en el dispositivo (sin respuestas inventadas).
class ChatController extends ChangeNotifier {
  ChatController(this._store, {SocialService? remote}) : _remote = remote;

  final LocalStore _store;
  final SocialService? _remote;

  /// Se llama cuando llega un mensaje nuevo (para refrescar la lista de chats).
  VoidCallback? onActivity;

  sb.RealtimeChannel? _channel;
  final Map<String, String> _convOfMatch = {}; // id de la persona -> conversación
  final Map<String, String> _matchOfConv = {}; // conversación -> id de la persona
  String? _openConv;

  /// Conversación abierta en pantalla (para no avisar de sus mensajes).
  String? get openConversationId => _openConv;
  int _tempCounter = 0;
  String? _userId;
  Map<String, List<ChatMessage>> _threads = {};
  int _idCounter = 0;

  List<ChatMessage> messages(String matchId) =>
      List.unmodifiable(_threads[matchId] ?? const <ChatMessage>[]);

  ChatMessage? lastMessage(String matchId) {
    final list = _threads[matchId];
    return (list == null || list.isEmpty) ? null : list.last;
  }

  /// Modo real: guarda qué conversación corresponde a cada conexión.
  void registerConnections(List<MusicMatch> connections) {
    for (final m in connections) {
      final conv = m.conversationId;
      if (conv == null) continue;
      _convOfMatch[m.id] = conv;
      _matchOfConv[conv] = m.id;
    }
  }

  void _onRemoteInsert(String conv) {
    final matchId = _matchOfConv[conv];
    if (matchId != null && (_threads.containsKey(matchId) || conv == _openConv)) {
      _loadThread(matchId);
    }
    if (conv == _openConv) _remote?.markRead(conv).catchError((Object _) {});
    onActivity?.call();
  }

  Future<void> _loadThread(String matchId) async {
    final remote = _remote;
    final conv = _convOfMatch[matchId];
    if (remote == null || conv == null) return;
    try {
      final list = await remote.messages(conv);
      _threads = {..._threads, matchId: list};
      notifyListeners();
    } catch (e) {
      debugPrint('Error al cargar mensajes: $e');
    }
  }

  /// Motivo del último envío fallido (para mostrarlo en pantalla).
  String? lastSendError;

  /// Se llama al salir de una conversación abierta.
  void leaveConversation() => _openConv = null;

  void bind(String? userId) {
    _userId = userId;
    _threads = {};
    final remote = _remote;
    if (remote != null) {
      final old = _channel;
      _channel = null;
      if (old != null) remote.unsubscribe(old);
      _convOfMatch.clear();
      _matchOfConv.clear();
      _openConv = null;
      if (userId != null) _channel = remote.subscribeMessages(_onRemoteInsert);
      notifyListeners();
      return;
    }
    if (userId != null) {
      final json = _store.readMap(StoreKeys.chat(userId));
      json?.forEach((matchId, value) {
        if (value is List) {
          _threads[matchId] = value
              .whereType<Map<String, dynamic>>()
              .map(ChatMessage.fromJson)
              .toList();
        }
      });
    }
    notifyListeners();
  }

  void openConversation(MusicMatch match) {
    final remote = _remote;
    if (remote != null) {
      final conv = match.conversationId ?? _convOfMatch[match.id];
      if (conv == null) return;
      _convOfMatch[match.id] = conv;
      _matchOfConv[conv] = match.id;
      _openConv = conv;
      _loadThread(match.id);
      remote.markRead(conv).then((_) => onActivity?.call()).catchError((Object _) {});
      return;
    }
  }

  /// Borra la conversación solo para mí (la otra persona conserva la suya).
  /// Devuelve false si no se pudo.
  Future<bool> deleteConversation(MusicMatch match) async {
    final remote = _remote;
    if (remote == null) {
      _threads = {..._threads}..remove(match.id);
      _save();
      notifyListeners();
      return true;
    }
    final conv = match.conversationId ?? _convOfMatch[match.id];
    if (conv == null) return false;
    try {
      await remote.deleteConversation(conv);
      _threads = {..._threads}..remove(match.id);
      if (_openConv == conv) _openConv = null;
      notifyListeners();
      onActivity?.call();
      return true;
    } catch (e) {
      debugPrint('Error al eliminar la conversación: $e');
      return false;
    }
  }

  /// Abre (o crea) el chat con un amigo. Solo con Supabase.
  Future<MusicMatch> friendChat({
    required String id,
    required String name,
    String? username,
  }) async {
    final remote = _remote;
    if (remote == null) {
      throw ChatException('Los chats con amigos necesitan conexión con Supabase');
    }
    try {
      final conv = await remote.openFriendConversation(id);
      _convOfMatch[id] = conv;
      _matchOfConv[conv] = id;
      onActivity?.call();
      return MusicMatch(
        id: id,
        name: name,
        age: 0,
        compatibility: 0,
        bio: '',
        sharedTags: const [],
        username: username,
        conversationId: conv,
        isFriend: true,
      );
    } catch (e) {
      debugPrint('Error al abrir el chat con un amigo: $e');
      throw ChatException(SocialService.friendlyError(e));
    }
  }

  /// Devuelve false si no se pudo enviar (modo real).
  Future<bool> send(MusicMatch match, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return true;
    if (_remote != null) {
      return _sendRemote(match, text: clean);
    }
    _add(match.id, text: clean, fromMe: true);
    return true;
  }

  Future<bool> sendSong(MusicMatch match, SharedSong song) async {
    if (_remote != null) {
      return _sendRemote(match, song: song);
    }
    _add(match.id, song: song, fromMe: true);
    return true;
  }

  Future<bool> _sendRemote(MusicMatch match,
      {String? text, SharedSong? song}) async {
    final remote = _remote!;
    final conv = match.conversationId ?? _convOfMatch[match.id];
    if (conv == null) return false;
    // Se muestra enseguida; al confirmar el servidor se reemplaza por el real.
    final temp = ChatMessage(
      id: 'tmp-${_tempCounter++}',
      fromMe: true,
      sentAt: DateTime.now(),
      text: text ?? '',
      song: song,
    );
    _threads = {
      ..._threads,
      match.id: [...(_threads[match.id] ?? const <ChatMessage>[]), temp],
    };
    notifyListeners();
    try {
      if (song != null) {
        await remote.sendSong(conv, song);
      } else {
        await remote.sendText(conv, text!);
      }
      await _loadThread(match.id);
      onActivity?.call();
      return true;
    } catch (e) {
      debugPrint('Error al enviar mensaje: $e');
      lastSendError = SocialService.friendlyError(e);
      _threads = {
        ..._threads,
        match.id: [
          for (final m in _threads[match.id] ?? const <ChatMessage>[])
            if (m.id != temp.id) m,
        ],
      };
      notifyListeners();
      return false;
    }
  }

  void _add(String matchId,
      {String text = '', SharedSong? song, required bool fromMe}) {
    final message = ChatMessage(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}',
      fromMe: fromMe,
      sentAt: DateTime.now(),
      text: text,
      song: song,
    );
    _threads = {
      ..._threads,
      matchId: [...(_threads[matchId] ?? const <ChatMessage>[]), message],
    };
    notifyListeners();
    _save();
  }

  void _save() {
    final id = _userId;
    if (id == null) return;
    _store.writeJson(StoreKeys.chat(id), {
      for (final entry in _threads.entries)
        entry.key: entry.value.map((m) => m.toJson()).toList(),
    });
  }
}
