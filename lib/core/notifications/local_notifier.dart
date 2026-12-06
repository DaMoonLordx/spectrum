// Proporciona utilidades para detectar la plataforma actual
// (Android, iOS, Web, etc.) y funciones de depuración.
import 'package:flutter/foundation.dart';

// Paquete encargado de mostrar notificaciones locales.
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// Base de datos de zonas horarias.
import 'package:timezone/data/latest_all.dart' as tzdata;

// Manejo de fechas y horas con zona horaria.
import 'package:timezone/timezone.dart' as tz;

/// Gestiona las notificaciones locales del sistema.
///
/// Estas son las notificaciones que aparecen fuera de la aplicación,
/// directamente en el dispositivo.
///
/// Compatible con Android e iOS.
/// En otras plataformas simplemente no realiza ninguna acción.
class LocalNotifier {

  /// Instancia principal del plugin de notificaciones.
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Indica si el sistema de notificaciones ya fue inicializado.
  bool _ready = false;

  /// Función que se ejecuta cuando el usuario toca una notificación.
  ///
  /// El payload suele indicar el tipo de contenido:
  /// por ejemplo "mensaje", "social" o "racha".
  void Function(String? payload)? onTap;

  /// IDs reservados para los recordatorios de racha.
  static const _streakIds = [9001, 9002];

  /// Generador de IDs para notificaciones normales.
  int _nextId = 1;

  /// Verifica si la plataforma actual soporta
  /// notificaciones locales.
  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Inicializa el sistema de notificaciones.
  Future<void> init() async {
    if (!_supported || _ready) return;

    try {
      // Inicializa las zonas horarias.
      tzdata.initializeTimeZones();

      // Define la zona horaria local utilizada
      // para programar recordatorios.
      tz.setLocalLocation(
        tz.getLocation('America/Mexico_City'),
      );

      // Configuración inicial del plugin.
      await _plugin.initialize(
        settings: const InitializationSettings(

          // Configuración para Android.
          android: AndroidInitializationSettings(
            '@mipmap/ic_launcher',
          ),

          // Configuración para iOS.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),

        // Se ejecuta cuando el usuario abre
        // una notificación.
        onDidReceiveNotificationResponse: (r) =>
            onTap?.call(r.payload),
      );

      _ready = true;
    } catch (e) {
      debugPrint(
        'Notificaciones no disponibles: $e',
      );
    }
  }

  /// Solicita permisos para mostrar notificaciones.
  ///
  /// Especialmente necesario en Android 13+ e iOS.
  /// Generalmente se llama una sola vez después
  /// de iniciar sesión.
  Future<void> requestPermission() async {
    if (!_ready) return;

    try {
      // Permisos Android.
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      // Permisos iOS.
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
    } catch (e) {
      debugPrint(
        'Permiso de notificaciones: $e',
      );
    }
  }

  /// Crea la configuración visual de una notificación.
  ///
  /// [channel] identifica el canal.
  /// [name] es el nombre visible para el usuario.
  static NotificationDetails _details(
    String channel,
    String name,
  ) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          name,

          // Hace que la notificación tenga
          // máxima prioridad.
          importance: Importance.high,
          priority: Priority.high,
        ),

        iOS: const DarwinNotificationDetails(),
      );

  /// Muestra una notificación inmediata.
  ///
  /// Canales disponibles:
  /// - mensajes
  /// - social
  /// - juegos
  Future<void> show({
    required String title,
    required String body,
    String channel = 'social',
    String? payload,
  }) async {
    if (!_ready) return;

    // Nombre visible según el canal.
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
        notificationDetails: _details(
          channel,
          name,
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint(
        'No se mostró la notificación: $e',
      );
    }
  }

  /// Programa recordatorios para mantener una racha activa.
  ///
  /// Los recordatorios se envían a las 19:00 hrs.
  ///
  /// [playedToday] evita programar la notificación
  /// del día actual si el usuario ya jugó.
  ///
  /// [streak] representa la cantidad de días
  /// consecutivos que lleva el usuario.
  Future<void> scheduleStreakReminders({
    required bool playedToday,
    required int streak,
  }) async {
    if (!_ready) return;

    // Elimina recordatorios anteriores.
    await cancelStreakReminders();

    final now = tz.TZDateTime.now(tz.local);

    // Primer recordatorio a las 7:00 PM.
    var first = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      19,
    );

    // Si ya jugó hoy o ya pasó la hora,
    // se mueve al día siguiente.
    if (playedToday || !first.isAfter(now)) {
      first = first.add(
        const Duration(days: 1),
      );
    }

    // Programa dos días de recordatorios.
    final days = [
      first,
      first.add(const Duration(days: 1)),
    ];

    for (var i = 0; i < days.length; i++) {

      // El primer recordatorio resalta la racha actual.
      final keep = streak > 0 && i == 0;

      try {
        await _plugin.zonedSchedule(
          id: _streakIds[i],

          title: keep
              ? '🔥 ¡No pierdas tu racha de $streak días!'
              : '🎮 ¿Una partida rápida?',

          body: keep
              ? 'Juega una partida hoy en Spectrum para mantenerla.'
              : 'Juega hoy y empieza una racha. ¡Tus amigos ya están sumando puntos!',

          scheduledDate: days[i],

          notificationDetails: _details(
            'juegos',
            'Juegos y racha',
          ),

          // Permite que Android la entregue incluso
          // en modo de ahorro de energía.
          androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,

          payload: 'racha',
        );
      } catch (e) {
        debugPrint(
          'No se programó el recordatorio: $e',
        );
      }
    }
  }

  /// Cancela todos los recordatorios de racha programados.
  Future<void> cancelStreakReminders() async {
    if (!_ready) return;

    for (final id in _streakIds) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {
        // Ignora errores al cancelar.
      }
    }
  }
}
