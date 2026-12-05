import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../../dashboard/domain/repositories/dashboard_repository.dart';
import '../../data/social_service.dart';

/// Resultado de dar "Me gusta".
enum LikeResult {
  /// Había "Me gusta" mutuo: ya pueden chatear.
  connected,

  /// Se registró; falta que la otra persona también dé "Me gusta".
  pending,

  /// No se pudo registrar.
  failed,
}

/// Personas sugeridas + decisiones de la persona (Me gusta / Pasar).
/// Las decisiones se guardan por cuenta: al volver a abrir la app no
/// reaparecen las personas que ya revisaste.
///
/// Con Supabase (modo real) las sugerencias, los "Me gusta" y las conexiones
/// vienen del servidor; sin él, de los datos de demostración locales.
class DiscoveryController extends ChangeNotifier {
  DiscoveryController(this._repository, this._store, {SocialService? remote})
      : _remote = remote {
    if (remote == null) {
      reload();
    } else {
      _isLoading = false;
    }
  }

  final DashboardRepository _repository;
  final LocalStore _store;
  final SocialService? _remote;

  /// Se llama cada vez que cambia la lista de conexiones (modo real).
  void Function(List<MusicMatch> connections)? onConnections;

  List<MusicMatch> _connections = [];
  List<MusicMatch> _chats = [];
  sb.RealtimeChannel? _channel;
  Timer? _debounce;

  String? _userId;
  List<MusicMatch> _all = [];
  bool _isLoading = true;
  List<String> _liked = [];
  List<String> _passed = [];

  bool get isLoading => _isLoading;
  List<MusicMatch> get all => List.unmodifiable(_all);

  bool get isRemote => _remote != null;

  /// Personas con las que ya hay conexión mutua.
  List<MusicMatch> get connections => _remote != null
      ? List.unmodifiable(_connections)
      : [
          for (final id in _liked)
            for (final m in _all)
              if (m.id == id) m,
        ];

  bool isConnected(String matchId) => _remote != null
      ? _connections.any((m) => m.id == matchId)
      : _liked.contains(matchId);

  /// Mis chats: conexiones y amigos (con conversación), sin los que borré.
  List<MusicMatch> get chats =>
      _remote != null ? List.unmodifiable(_chats) : connections;

  /// La conexión con esa persona (trae la conversación), o null.
  MusicMatch? connectionFor(String matchId) {
    for (final m in connections) {
      if (m.id == matchId) return m;
    }
    return null;
  }

  /// Personas pendientes de revisar, respetando los filtros de privacidad.
  List<MusicMatch> deck({
    required int ageMin,
    required int ageMax,
    required int maxKm,
  }) {
    return _all
        .where((m) =>
            !_liked.contains(m.id) &&
            !_passed.contains(m.id) &&
            // edad 0 = la persona la mantiene oculta: no se descarta por edad.
            (m.age == 0 || (m.age >= ageMin && m.age <= ageMax)) &&
            m.distanceKm <= maxKm)
        .toList();
  }

  /// Cuántas personas hay pendientes sin importar los filtros.
  int get pendingWithoutFilters => _all
      .where((m) => !_liked.contains(m.id) && !_passed.contains(m.id))
      .length;

  bool get hasPassed => _passed.isNotEmpty;

  MusicMatch? byName(String name) {
    for (final m in _all) {
      if (m.name == name) return m;
    }
    return null;
  }

  Future<void> reload() async {
    _isLoading = true;
    notifyListeners();
    try {
      final remote = _remote;
      if (remote != null) {
        _all = _userId == null ? [] : await remote.discover();
      } else {
        _all = await _repository.getMatches();
      }
    } catch (e) {
      debugPrint('Error al cargar personas: $e');
      _all = [];
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Vuelve a pedir las conexiones (nuevas conexiones, mensajes sin leer...).
  Future<void> refreshConnections() async {
    final remote = _remote;
    if (remote == null || _userId == null) return;
    try {
      _connections = await remote.myConnections();
      try {
        _chats = await remote.myChats();
      } catch (e) {
        // Si aún no se ejecutó supabase/chats_y_fotos.sql, se usan las conexiones.
        debugPrint('my_chats no disponible: $e');
        _chats = _connections;
      }
      notifyListeners();
      onConnections?.call([..._connections, ..._chats]);
    } catch (e) {
      debugPrint('Error al cargar conexiones: $e');
    }
  }

  void _scheduleRefresh() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), refreshConnections);
  }

  void bind(String? userId) {
    _userId = userId;
    _liked = [];
    _passed = [];
    final remote = _remote;
    if (remote != null) {
      _debounce?.cancel();
      final old = _channel;
      _channel = null;
      if (old != null) remote.unsubscribe(old);
      _connections = [];
      _chats = [];
      _all = [];
      if (userId != null) {
        _channel = remote.subscribeConnections(_scheduleRefresh);
        reload();
        refreshConnections();
      }
      notifyListeners();
      return;
    }
    if (userId != null) {
      final json = _store.readMap(StoreKeys.discovery(userId));
      List<String> ids(Object? v) =>
          v is List ? v.map((e) => '$e').toList() : <String>[];
      _liked = ids(json?['liked']);
      _passed = ids(json?['passed']);
    }
    notifyListeners();
  }

  Future<LikeResult> like(MusicMatch match) async {
    final remote = _remote;
    if (remote == null) {
      if (!_liked.contains(match.id)) {
        _liked = [..._liked, match.id];
        _passed = _passed.where((id) => id != match.id).toList();
        _save();
      }
      return LikeResult.connected;
    }
    if (isConnected(match.id)) return LikeResult.connected;
    // Se oculta de inmediato; si el servidor falla, se devuelve.
    _liked = [..._liked, match.id];
    notifyListeners();
    try {
      final res = await remote.react(match.id, like: true);
      if (res == 'conectados') {
        await refreshConnections();
        return LikeResult.connected;
      }
      return LikeResult.pending;
    } catch (e) {
      debugPrint('Error al dar Me gusta: $e');
      _liked = _liked.where((id) => id != match.id).toList();
      notifyListeners();
      return LikeResult.failed;
    }
  }

  void pass(MusicMatch match) {
    if (_passed.contains(match.id) || _liked.contains(match.id)) return;
    _passed = [..._passed, match.id];
    final remote = _remote;
    if (remote != null) {
      notifyListeners();
      remote.react(match.id, like: false).catchError((Object e) {
        debugPrint('Error al pasar: $e');
        return '';
      });
      return;
    }
    _save();
  }

  /// "Recargar lista": vuelve a mostrar a quienes pasaste (las conexiones se
  /// conservan). Con Supabase, quien pasaste ya no vuelve a aparecer.
  void resetPassed() {
    _passed = [];
    if (_remote != null) {
      notifyListeners();
      return;
    }
    _save();
  }

  void _save() {
    notifyListeners();
    final id = _userId;
    if (id != null) {
      _store.writeJson(
          StoreKeys.discovery(id), {'liked': _liked, 'passed': _passed});
    }
  }
}
