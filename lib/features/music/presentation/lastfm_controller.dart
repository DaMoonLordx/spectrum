import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../core/storage/local_store.dart';
import '../../../core/storage/store_keys.dart';
import '../../client/data/social_service.dart';
import '../../client/domain/entities/client_entities.dart';
import '../../client/presentation/controllers/profile_controller.dart';
import '../../dashboard/domain/entities/dashboard_entities.dart';
import '../../social/data/friends_service.dart';
import '../data/device_now_playing.dart';
import '../data/listenbrainz_api.dart';
import '../data/music_models.dart';
import '../data/spotify_api.dart';

/// La app de música de la persona, conectada a través de ListenBrainz
/// (reemplaza a Last.fm; las tablas y funciones del servidor son las mismas).
///
/// Flujo: [connect] verifica el usuario de ListenBrainz y lo guarda →
/// [sync] sube lo que escuchó para comparar con amigos y conexiones.
///
/// Mientras la app está abierta, cada ~45 s revisa qué suena ahora y lo avisa
/// al servidor ([_tick]) para que amigos y conexiones lo vean en su perfil.
class LastfmController extends ChangeNotifier with WidgetsBindingObserver {
  LastfmController(this._api, this._spotify, this._store, this._profile,
      {FriendsService? remote, DeviceNowPlaying? device})
      : _remote = remote,
        _device = device ?? DeviceNowPlaying();

  /// Lo que suena en el celular (Android, con "Acceso a notificaciones").
  final DeviceNowPlaying _device;
  StreamSubscription<DeviceTrack?>? _deviceSub;
  Timer? _deviceBeat;
  Scrobble? _deviceNow;
  String? _deviceKey; // título|artista tal como los dio el celular
  bool _deviceEnabled = false;
  bool _deviceAvailable = false;
  bool _listenerAvailable = false;
  late final _ResumeWatcher _resume = _ResumeWatcher(_recheckDevice);

  final ListenBrainzApi _api;
  final SpotifyApi _spotify;
  final LocalStore _store;
  final ProfileController _profile;
  final FriendsService? _remote;

  String? _userId;
  String? _username;
  DateTime? _lastSync;
  bool _busy = false;
  String? _error;
  List<Scrobble> _recent = [];

  static const _syncEvery = Duration(minutes: 30);
  static const _pollEvery = Duration(seconds: 45);

  /// Cada cuánto se repite el aviso de "sigue sonando" (el servidor lo da por
  /// terminado a los 6 min sin avisos).
  static const _heartbeat = Duration(minutes: 2);

  Timer? _poll;
  bool _ticking = false;
  String? _lastNowKey;
  DateTime? _lastPush;
  int _historySyncedUntil = 0; // segundos epoch de la última escucha ya subida
  Scrobble? _now;

  /// Id de la persona con sesión (para pedir su propio historial).
  String? get userId => _userId;

  /// true si hay servidor al que avisar (Supabase).
  bool get canShare => _remote != null;

  /// Lo que suena ahora mismo: primero lo que detecta el celular y, si no hay
  /// nada, lo que dice ListenBrainz en su última revisión.
  Scrobble? get nowPlaying => _deviceNow ?? _now;

  /// ¿Este celular puede detectar lo que suena? (solo Android)
  bool get deviceSupported => _device.supported && _deviceAvailable;

  /// ¿Es un celular Android? (aunque esta compilación no incluya la detección,
  /// se puede usar Pano Scrobbler)
  bool get isAndroid => _device.supported;

  /// ¿Ya se activó el permiso de "Acceso a notificaciones"?
  bool get deviceEnabled => _deviceEnabled;

  /// ¿Esta compilación trae también el servicio de "Acceso a notificaciones"?
  bool get listenerAvailable => _listenerAvailable;

  /// Abre los ajustes de Android para dar el permiso.
  Future<void> openDeviceSettings() => _device.openSettings();

  /// Vuelve a revisar el permiso (al regresar de los ajustes).
  Future<void> recheckDevice() => _recheckDevice();

  /// Lee directo de ListenBrainz (sin pasar por el servidor de Spectrum) para
  /// que tu propio perfil muestre algo aunque falle la subida.
  Future<void> refreshLocal() async {
    final user = _username;
    if (user == null) return;
    try {
      final recent = await _api.recentTracks(user, limit: 10);
      _recent = recent;
      _now = recent.where((r) => r.nowPlaying).firstOrNull;
      notifyListeners();
    } catch (e) {
      debugPrint('ListenBrainz (leer directo): $e');
    }
  }

  bool get isConfigured => _api.isConfigured;
  String? get username => _username;
  bool get isConnected => _username != null;
  DateTime? get lastSync => _lastSync;
  bool get isBusy => _busy;
  String? get error => _error;

  /// Lo último que escuchó (de la última sincronización).
  List<Scrobble> get recent => List.unmodifiable(_recent);

  Future<void> bind(String? userId) async {
    _stopPolling();
    _stopDevice();
    _deviceEnabled = false;
    _userId = userId;
    _now = null;
    _lastNowKey = null;
    _lastPush = null;
    _historySyncedUntil = 0;
    _username = null;
    _lastSync = null;
    _recent = [];
    _error = null;
    notifyListeners();
    if (userId == null) return;
    try {
      final remote = _remote;
      if (remote != null) {
        final link = await remote.myLastfm();
        if (_userId != userId) return;
        _username = link?.username;
        _lastSync = link?.lastSync;
      } else {
        final json = _store.readMap(StoreKeys.lastfm(userId));
        _username = json?['username'] as String?;
        _lastSync = DateTime.tryParse('${json?['lastSync']}');
      }
    } catch (e) {
      debugPrint('ListenBrainz (cargar): $e');
    }
    notifyListeners();
    if (_userId == userId) _startDevice();
    final last = _lastSync;
    if (isConnected && (last == null || DateTime.now().difference(last) > _syncEvery)) {
      await sync();
    }
    if (_userId == userId) _startPolling();
  }

  // ----------------------------------------------- escuchando ahora (tiempo real)

  void _startPolling() {
    _stopPolling();
    if (!isConnected || _remote == null) return;
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(_pollEvery, (_) => _tick());
    _tick();
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Con la app en segundo plano se pausa (ahorra batería y datos).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_poll == null && isConnected) _startPolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _poll?.cancel();
      _poll = null;
    }
  }

  // ------------------------------------------ detección en el celular (Android)

  Future<void> _startDevice() async {
    _stopDevice();
    if (!_device.supported) return;
    _deviceAvailable = await _device.isAvailable();
    if (!_deviceAvailable) {
      notifyListeners();
      return;
    }
    WidgetsBinding.instance.addObserver(_resume);
    final st = await _device.status();
    _listenerAvailable = st.listenerDeclared;
    _deviceEnabled = st.enabled;
    notifyListeners();
    _deviceSub = _device.stream.listen(_onDevice);
    if (_deviceEnabled) _onDevice(await _device.current());
  }

  void _stopDevice() {
    _deviceSub?.cancel();
    _deviceSub = null;
    _deviceBeat?.cancel();
    _deviceBeat = null;
    _deviceNow = null;
    _deviceKey = null;
    WidgetsBinding.instance.removeObserver(_resume);
  }

  Future<void> _recheckDevice() async {
    if (!deviceSupported || _userId == null) return;
    final st = await _device.status();
    _listenerAvailable = st.listenerDeclared;
    final enabled = st.enabled;
    if (enabled != _deviceEnabled) {
      _deviceEnabled = enabled;
      notifyListeners();
    }
    if (enabled) _onDevice(await _device.current());
  }

  void _onDevice(DeviceTrack? t) {
    if (_userId == null) return;
    if (t == null) {
      if (_deviceNow == null) return;
      _deviceNow = null;
      _deviceKey = null;
      _deviceBeat?.cancel();
      _deviceBeat = null;
      notifyListeners();
      _pushNow(null);
      return;
    }
    if (!_deviceEnabled) {
      _deviceEnabled = true; // si llega una canción, la detección funciona
      notifyListeners();
    }
    final raw = '${t.title.trim().toLowerCase()}|${t.artist.trim().toLowerCase()}';
    if (raw == _deviceKey && _deviceNow != null) return; // la misma canción
    _deviceKey = raw;
    final song = SharedSong(title: t.title, artist: t.artist, id: t.spotifyId);
    _deviceNow = Scrobble(song: song, nowPlaying: true);
    notifyListeners();
    _pushNow(song);
    _enrich(song, raw);
    // Mientras siga sonando se repite el aviso (el servidor lo da por terminado a los 6 min).
    _deviceBeat ??= Timer.periodic(_heartbeat, (_) {
      final current = _deviceNow?.song;
      if (current != null) _pushNow(current);
    });
  }

  /// Avisa al servidor qué suena (o que ya no suena nada).
  Future<void> _pushNow(SharedSong? song) async {
    final remote = _remote;
    if (remote == null) return;
    try {
      await remote.setNowPlaying(song);
      _lastNowKey = song?.key;
      _lastPush = DateTime.now();
    } catch (e) {
      debugPrint('Escuchando ahora (subir): $e');
    }
  }

  /// Busca la canción en Spotify para tener portada y datos; si no hay una
  /// coincidencia clara, se queda con lo que dijo el celular.
  Future<void> _enrich(SharedSong song, String raw) async {
    try {
      final found = await _spotify.searchTracks('${song.title} ${song.artist}', limit: 5);
      final title = song.title.trim().toLowerCase();
      final artist = song.artist.trim().toLowerCase();
      SharedSong? match;
      for (final f in found) {
        final ft = f.title.trim().toLowerCase();
        final fa = f.artist.trim().toLowerCase();
        if (ft == title && (fa.contains(artist) || artist.contains(fa))) {
          match = f;
          break;
        }
      }
      if (match == null || _deviceKey != raw) return;
      _deviceNow = Scrobble(song: match, nowPlaying: true);
      notifyListeners();
      _pushNow(match);
    } catch (e) {
      debugPrint('Escuchando ahora (portada): $e');
    }
  }

  static int _secs(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

  List<Map<String, dynamic>> _datedRows(List<Scrobble> list) => [
        for (final s in list)
          if (s.playedAt != null)
            {...s.song.toJson(), 'played_at': _secs(s.playedAt!)},
      ];

  /// Revisa qué suena y sube lo nuevo: la canción de ahora y las escuchas que
  /// todavía no estaban en el historial.
  Future<void> _tick() async {
    final user = _username;
    final remote = _remote;
    if (user == null || remote == null || _busy || _ticking) return;
    _ticking = true;
    try {
      final recent = await _api.recentTracks(user, limit: 10);
      Scrobble? now;
      for (final s in recent) {
        if (s.nowPlaying) {
          now = s;
          break;
        }
      }
      _now = now;

      // Si el celular ya detecta la canción, esa manda (es en tiempo real).
      if (_deviceNow == null) {
        // 1) Lo que suena ahora: primero, que es lo más importante y lo que
        //    más rápido debe verse.
        final key = now?.song.key;
        final due = _lastPush == null || DateTime.now().difference(_lastPush!) > _heartbeat;
        if (key != _lastNowKey || (key != null && due)) {
          try {
            await remote.setNowPlaying(now?.song);
            _lastNowKey = key;
            _lastPush = DateTime.now();
          } catch (e) {
            debugPrint('Escuchando ahora (subir): $e');
          }
        }
      }

      // 2) El historial: si falla, no afecta a "escuchando ahora".
      final fresh = [
        for (final r in _datedRows(recent))
          if ((r['played_at'] as int) > _historySyncedUntil) r,
      ];
      if (fresh.isNotEmpty) {
        try {
          await remote.syncListenHistory(fresh);
          _historySyncedUntil = fresh
              .map((r) => r['played_at'] as int)
              .reduce((a, b) => a > b ? a : b);
        } catch (e) {
          debugPrint('Historial (subir): $e');
        }
      }
      notifyListeners();
    } on MusicApiException catch (e) {
      debugPrint('Escuchando ahora: ${e.message}');
    } catch (e) {
      debugPrint('Escuchando ahora: $e');
    } finally {
      _ticking = false;
    }
  }

  Future<T?> _guard<T>(Future<T> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      return await action();
    } on MusicApiException catch (e) {
      _error = e.message;
    } on ProfileSaveException catch (e) {
      _error = e.message;
    } catch (e) {
      debugPrint('ListenBrainz: $e');
      _error = SocialService.friendlyError(e);
    } finally {
      _busy = false;
      notifyListeners();
    }
    return null;
  }

  /// Verifica el usuario de ListenBrainz, lo guarda y sincroniza.
  Future<bool> connect(String username) async {
    final ok = await _guard(() async {
      final name = await _api.verifyUser(username);
      await _remote?.linkLastfm(name);
      _username = name;
      _saveLocal();
      return true;
    });
    if (ok == true) {
      await sync();
      _startPolling();
    }
    return ok == true;
  }

  Future<void> disconnect() async {
    _stopPolling();
    await _guard(() async {
      await _remote?.unlinkLastfm();
      _username = null;
      _lastSync = null;
      _recent = [];
      _now = null;
      _lastNowKey = null;
      _lastPush = null;
      final id = _userId;
      if (id != null) await _store.remove(StoreKeys.lastfm(id));
      return true;
    });
  }

  /// Descarga lo que escuchó y lo sube al servidor para comparar.
  Future<void> sync() async {
    final user = _username;
    if (user == null || _busy) return;
    await _guard(() async {
      final recent = await _api.recentTracks(user);
      // Las estadísticas son un extra: si fallan, igual se sube lo escuchado.
      List<TopItem> artists = const [];
      try {
        artists = await _api.topArtists(user);
      } catch (e) {
        debugPrint('ListenBrainz (artistas más escuchados): $e');
      }
      _recent = recent;
      _now = recent.where((r) => r.nowPlaying).firstOrNull;

      // Una fila por canción, con cuántas veces sonó y cuándo fue la última.
      final byKey = <String, Map<String, dynamic>>{};
      for (final s in recent) {
        final at = s.playedAt ?? DateTime.now();
        final row = byKey.putIfAbsent(s.song.key, () => {
              ...s.song.toJson(),
              'plays': 0,
              'last_played': 0,
            });
        row['plays'] = (row['plays'] as int) + 1;
        final secs = at.millisecondsSinceEpoch ~/ 1000;
        if (secs > (row['last_played'] as int)) row['last_played'] = secs;
      }
      await _remote?.syncLastfm(
        byKey.values.toList(),
        [for (final a in artists) {'name': a.name, 'plays': a.plays}],
      );
      // Historial con la fecha exacta de cada escucha (si falla, no frena el resto).
      final dated = _datedRows(recent);
      try {
        await _remote?.syncListenHistory(dated);
        if (dated.isNotEmpty) {
          final newest =
              dated.map((r) => r['played_at'] as int).reduce((a, b) => a > b ? a : b);
          if (newest > _historySyncedUntil) _historySyncedUntil = newest;
        }
      } catch (e) {
        debugPrint('Historial (subir): $e');
      }
      // Lo que suena ahora, sin esperar al siguiente minuto.
      try {
        final key = _now?.song.key;
        await _remote?.setNowPlaying(_now?.song);
        _lastNowKey = key;
        _lastPush = DateTime.now();
      } catch (e) {
        debugPrint('Escuchando ahora (subir): $e');
      }
      _lastSync = DateTime.now();
      _saveLocal();
      return true;
    });
  }

  /// Nombres de tus artistas más escuchados (para sugerirlos al elegir
  /// favoritos). Vacío si no hay app conectada o no se pudo leer.
  Future<List<String>> topArtistNames({int limit = 8}) async {
    final user = _username;
    if (user == null) return const [];
    try {
      return [for (final a in await _api.topArtists(user, limit: limit)) a.name];
    } catch (e) {
      debugPrint('ListenBrainz (artistas): $e');
      return const [];
    }
  }

  /// Llena el perfil con tus 5 artistas y 6 canciones más escuchadas del
  /// último mes (las canciones se buscan en Spotify para tener portada e id).
  /// Si ListenBrainz aún no calculó tus estadísticas, se cuentan tus últimas
  /// escuchas. Devuelve null si falló (el motivo queda en [error]).
  Future<ImportResult?> importFavorites() async {
    final user = _username;
    if (user == null) return null;
    return _guard(() async {
      final artists = await _api.topArtists(user, limit: 5);
      final tracks = await _api.topTracks(user, limit: MusicProfile.maxSongs);
      final songs = <SharedSong>[];
      for (final t in tracks) {
        final artist = t.artist ?? '';
        SharedSong song = SharedSong(title: t.name, artist: artist);
        try {
          final found = await _spotify.searchTracks(
              '${t.name} $artist'.trim(), limit: 1);
          if (found.isNotEmpty) song = found.first;
        } catch (e) {
          // Se guarda sin portada si Spotify no responde.
          debugPrint('Spotify (buscar ${t.name}): $e');
        }
        if (!songs.contains(song)) songs.add(song);
      }
      final names = [for (final a in artists) a.name];
      if (songs.isEmpty && names.isEmpty) {
        return const ImportResult(songs: 0, artists: 0);
      }
      await _profile.update((c) {
        final rest = c.artists.where((n) => !names.contains(n));
        return c.copyWith(
          // Tus más escuchados primero; el resto de tus favoritos se conserva.
          artists: [...names, ...rest].take(10).toList(),
          songs: songs.isEmpty ? c.songs : songs.take(MusicProfile.maxSongs).toList(),
        );
      });
      return ImportResult(songs: songs.length, artists: names.length);
    });
  }

  void _saveLocal() {
    final id = _userId;
    if (id == null) return;
    _store.writeJson(StoreKeys.lastfm(id), {
      'username': _username,
      'lastSync': _lastSync?.toIso8601String(),
    });
  }
}

/// Lo que se agregó al perfil con [LastfmController.importFavorites].
class ImportResult {
  const ImportResult({required this.songs, required this.artists});

  final int songs;
  final int artists;

  bool get isEmpty => songs == 0 && artists == 0;
}

/// Avisa cuando la app vuelve al frente (por ejemplo, después de dar el permiso
/// en los ajustes de Android).
class _ResumeWatcher with WidgetsBindingObserver {
  _ResumeWatcher(this.onResume);

  final VoidCallback onResume;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResume();
  }
}
