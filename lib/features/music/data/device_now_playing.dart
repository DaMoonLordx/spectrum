import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Canción que suena en otra app de música del celular.
class DeviceTrack {
  const DeviceTrack(
      {required this.title,
      required this.artist,
      this.album,
      this.durationMs,
      this.app,
      this.spotifyId});

  final String title;
  final String artist;
  final String? album;
  final int? durationMs;

  /// Paquete de la app que la reproduce (por ejemplo com.spotify.music).
  final String? app;

  /// Id de la canción en Spotify (si el aviso de Spotify lo trae).
  final String? spotifyId;

  static DeviceTrack? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final title = '${raw['title'] ?? ''}'.trim();
    final artist = '${raw['artist'] ?? ''}'.trim();
    if (title.isEmpty || artist.isEmpty) return null;
    final d = raw['durationMs'];
    return DeviceTrack(
      title: title,
      artist: artist,
      album: raw['album'] == null ? null : '${raw['album']}',
      durationMs: d is num ? d.toInt() : null,
      app: raw['app'] == null ? null : '${raw['app']}',
      spotifyId: (raw['spotifyId'] == null || '${raw['spotifyId']}'.isEmpty)
          ? null
          : '${raw['spotifyId']}',
    );
  }
}

/// Qué formas de detección hay y cuáles ya están activas.
class DeviceStatus {
  const DeviceStatus({
    this.listenerDeclared = false,
    this.listenerEnabled = false,
    this.sawBroadcast = false,
  });

  /// Esta compilación trae el servicio de "Acceso a notificaciones" (CON_NOTIFICACIONES=1).
  final bool listenerDeclared;

  /// La persona ya le dio ese permiso.
  final bool listenerEnabled;

  /// Ya llegó algún aviso de Spotify (se activó "Device Broadcast Status").
  final bool sawBroadcast;

  bool get enabled => listenerEnabled || sawBroadcast;
}

/// Lee lo que suena en el celular. Funciona por los avisos de Spotify (ajuste
/// "Device Broadcast Status" de Spotify, sin permisos especiales) y, en compilaciones
/// personales, también por el "Acceso a notificaciones" de Android. Solo en Android.
class DeviceNowPlaying {
  static const _method = MethodChannel('spectrum/now_playing');
  static const _events = EventChannel('spectrum/now_playing/events');

  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Los avisos de Spotify van siempre incluidos en Android.
  Future<bool> isAvailable() async {
    if (!supported) return false;
    try {
      return await _method.invokeMethod<bool>('isAvailable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Estado detallado de las formas de detección.
  Future<DeviceStatus> status() async {
    if (!supported) return const DeviceStatus();
    try {
      final m = await _method.invokeMethod<Object?>('status');
      if (m is! Map) return const DeviceStatus();
      return DeviceStatus(
        listenerDeclared: m['listenerDeclared'] == true,
        listenerEnabled: m['listenerEnabled'] == true,
        sawBroadcast: m['sawBroadcast'] == true,
      );
    } on PlatformException {
      return const DeviceStatus();
    } on MissingPluginException {
      return const DeviceStatus();
    }
  }

  /// ¿Ya hay alguna forma de detección activa?
  Future<bool> isEnabled() async {
    if (!supported) return false;
    try {
      return await _method.invokeMethod<bool>('isEnabled') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Abre la pantalla de Android donde se activa "Acceso a notificaciones".
  Future<void> openSettings() async {
    if (!supported) return;
    try {
      await _method.invokeMethod<bool>('openSettings');
    } on PlatformException {
      // Sin pantalla de ajustes: no hay nada más que hacer.
    } on MissingPluginException {
      // Compilación sin la parte de Android.
    }
  }

  /// Lo que suena justo ahora (null si nada).
  Future<DeviceTrack?> current() async {
    if (!supported) return null;
    try {
      return DeviceTrack.fromMap(await _method.invokeMethod<Object?>('current'));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Cambios: una canción nueva, o null cuando se detiene la música.
  Stream<DeviceTrack?> get stream {
    if (!supported) return const Stream.empty();
    return _events.receiveBroadcastStream().map(DeviceTrack.fromMap).handleError((Object _) {});
  }
}
