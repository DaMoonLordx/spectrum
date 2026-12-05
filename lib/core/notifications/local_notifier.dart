import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notificaciones del sistema (las que salen arriba en el celular).
///
/// Funciona en Android e iOS. En otras plataformas no hace nada (las
/// notificaciones se siguen viendo en la campanita de la app).
class LocalNotifier {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Al tocar una notificación (payload = tipo, por ejemplo "mensaje").
  void Function(String? payload)? onTap;

  static const _streakIds = [9001, 9002];
  int _nextId = 1;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('America/Mexico_City'));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => onTap?.call(r.payload),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notificaciones no disponibles: $e');
    }
  }

  /// Pide permiso (Android 13+ e iOS). Se llama una vez al iniciar sesión.
  Future<void> requestPermission() async {
    if (!_ready) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('Permiso de notificaciones: $e');
    }
  }

  static NotificationDetails _details(String channel, String name) => NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          name,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  /// Canales: 'mensajes', 'social' o 'juegos'.
  Future<void> show({
    required String title,
    required String body,
    String channel = 'social',
    String? payload,
  }) async {
    if (!_ready) return;
    final name = switch (channel) {
      'mensajes' => 'Mensajes',
      'juegos' => 'Juegos y racha',
      _ => 'Amigos y conexiones',
    };
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: _details(channel, name),
        payload: payload,
      );
    } catch (e) {
      debugPrint('No se mostró la notificación: $e');
    }
  }

  /// Programa los recordatorios de racha a las 19:00 de los próximos días
  /// en que todavía no hayas jugado. [playedToday] evita el de hoy.
  Future<void> scheduleStreakReminders({required bool playedToday, required int streak}) async {
    if (!_ready) return;
    await cancelStreakReminders();
    final now = tz.TZDateTime.now(tz.local);
    var first = tz.TZDateTime(tz.local, now.year, now.month, now.day, 19);
    if (playedToday || !first.isAfter(now)) first = first.add(const Duration(days: 1));
    final days = [first, first.add(const Duration(days: 1))];
    for (var i = 0; i < days.length; i++) {
      final keep = streak > 0 && i == 0;
      try {
        await _plugin.zonedSchedule(
          id: _streakIds[i],
          title: keep ? '🔥 ¡No pierdas tu racha de $streak días!' : '🎮 ¿Una partida rápida?',
          body: keep
              ? 'Juega una partida hoy en Spectrum para mantenerla.'
              : 'Juega hoy y empieza una racha. ¡Tus amigos ya están sumando puntos!',
          scheduledDate: days[i],
          notificationDetails: _details('juegos', 'Juegos y racha'),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'racha',
        );
      } catch (e) {
        debugPrint('No se programó el recordatorio: $e');
      }
    }
  }

  Future<void> cancelStreakReminders() async {
    if (!_ready) return;
    for (final id in _streakIds) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {}
    }
  }
}
