import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/notifications/local_notifier.dart';
import '../client/presentation/controllers/chat_controller.dart';
import '../client/presentation/controllers/game_controller.dart';
import '../settings/presentation/controllers/user_settings_controller.dart';
import '../social/presentation/social_controller.dart';

/// Una notificación de la bandeja (campanita).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    this.fromId,
    this.conversationId,
  });

  final int id;

  /// mensaje | solicitud | amistad | conexion | me_gusta | ranking
  final String kind;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;

  /// Quién la provocó (para abrir su perfil).
  final String? fromId;
  final String? conversationId;

  factory AppNotification.fromJson(Map<String, dynamic> j) {
    final data = j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : const <String, dynamic>{};
    return AppNotification(
      id: j['id'] is int ? j['id'] as int : int.tryParse('${j['id']}') ?? 0,
      kind: '${j['kind'] ?? ''}',
      title: '${j['title'] ?? ''}',
      body: '${j['body'] ?? ''}',
      createdAt: DateTime.tryParse('${j['created_at']}')?.toLocal() ?? DateTime.now(),
      read: j['read_at'] != null,
      fromId: data['from_id'] as String?,
      conversationId: data['conversation_id'] as String?,
    );
  }

  AppNotification markRead() => AppNotification(
        id: id,
        kind: kind,
        title: title,
        body: body,
        createdAt: createdAt,
        read: true,
        fromId: fromId,
        conversationId: conversationId,
      );
}

/// Notificaciones: bandeja en la app (tiempo real con Supabase), aviso del
/// sistema según tus ajustes y recordatorios de racha.
class NotificationsController extends ChangeNotifier {
  NotificationsController({
    required this.notifier,
    required this.settings,
    required this.games,
    required this.chat,
    required this.social,
    sb.SupabaseClient? client,
  }) : _client = client {
    settings.addListener(_reschedule);
    games.addListener(_reschedule);
  }

  final LocalNotifier notifier;
  final UserSettingsController settings;
  final GameController games;
  final ChatController chat;
  final SocialController social;
  final sb.SupabaseClient? _client;

  String? _userId;
  sb.RealtimeChannel? _channel;
  List<AppNotification> _items = [];
  bool _askedPermission = false;

  List<AppNotification> get items => List.unmodifiable(_items);
  int get unread => _items.where((n) => !n.read).length;
  bool get isRemote => _client != null;

  Future<void> bind(String? userId) async {
    if (userId == _userId) return;
    final old = _channel;
    _channel = null;
    final client = _client;
    if (old != null && client != null) {
      client.removeChannel(old).catchError((Object _) => 'ok');
    }
    _userId = userId;
    _items = [];
    notifyListeners();
    if (userId == null) {
      await notifier.cancelStreakReminders();
      return;
    }
    if (!_askedPermission) {
      _askedPermission = true;
      await notifier.requestPermission();
    }
    _reschedule();
    if (client == null) return;
    await refresh();
    _channel = client
        .channel('spectrum-notifications-$userId')
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: sb.PostgresChangeFilter(
            type: sb.PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) => _onNew(AppNotification.fromJson(payload.newRecord)),
        )
        .subscribe();
  }

  Future<void> refresh() async {
    final client = _client;
    if (client == null || _userId == null) return;
    try {
      final res = await client.rpc('my_notifications', params: {'p_limit': 60});
      _items = [
        if (res is List)
          for (final r in res)
            if (r is Map) AppNotification.fromJson(Map<String, dynamic>.from(r)),
      ];
      notifyListeners();
    } catch (e) {
      debugPrint('Notificaciones: $e');
    }
  }

  Future<void> markAllRead() async {
    if (unread == 0) return;
    _items = [for (final n in _items) n.read ? n : n.markRead()];
    notifyListeners();
    try {
      await _client?.rpc('mark_notifications_read');
    } catch (e) {
      debugPrint('Notificaciones (leídas): $e');
    }
  }

  void _onNew(AppNotification n) {
    if (_items.any((x) => x.id == n.id)) return;
    _items = [n, ..._items];
    notifyListeners();

    // Lo que cambia en otras pantallas.
    if (n.kind == 'solicitud' || n.kind == 'amistad') social.refreshFriends();
    if (n.kind == 'ranking') social.refreshStatus();

    // ¿Se muestra arriba en el celular?
    final s = settings.notifications;
    final allowed = switch (n.kind) {
      'mensaje' => s.messages,
      'solicitud' || 'amistad' => s.friendRequests,
      'conexion' => s.newConnections,
      'me_gusta' => s.newLikes,
      'ranking' => s.ranking,
      _ => true,
    };
    if (!allowed || s.isQuietAt(DateTime.now())) return;
    // No avisar del chat que tienes abierto.
    if (n.kind == 'mensaje' && n.conversationId != null &&
        n.conversationId == chat.openConversationId) {
      return;
    }
    notifier.show(
      title: n.title,
      body: n.body,
      channel: n.kind == 'mensaje' ? 'mensajes' : (n.kind == 'ranking' ? 'juegos' : 'social'),
      payload: n.kind,
    );
  }

  /// Vuelve a programar el recordatorio de racha (al jugar o cambiar ajustes).
  void _reschedule() {
    if (_userId == null) return;
    if (!settings.notifications.streakReminder) {
      notifier.cancelStreakReminders();
      return;
    }
    notifier.scheduleStreakReminders(
      playedToday: games.playedToday,
      streak: games.streak,
    );
  }

  @override
  void dispose() {
    settings.removeListener(_reschedule);
    games.removeListener(_reschedule);
    super.dispose();
  }
}
