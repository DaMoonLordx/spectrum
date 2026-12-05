import 'package:flutter/foundation.dart';

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../../core/utils/formatters.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../data/social_service.dart';
import '../../domain/entities/client_entities.dart';

/// Error al guardar el perfil, con un mensaje listo para mostrar.
class ProfileSaveException implements Exception {
  ProfileSaveException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Perfil musical del cliente. Con Supabase vive en el servidor; en modo
/// demostración se guarda por cuenta en el dispositivo.
class ProfileController extends ChangeNotifier {
  ProfileController(this._store, {SocialService? remote}) : _remote = remote;

  final LocalStore _store;
  final SocialService? _remote;
  String? _userId;
  MusicProfile? _profile;
  String? _remoteLoadedFor;
  String? _serverUsername;

  /// Perfil actual (si no hay sesión devuelve uno vacío).
  MusicProfile get profile => _profile ?? _blank(null);

  bool get setupDone => _profile?.setupDone ?? false;

  /// Con Supabase: descarga el perfil del servidor (se espera antes de decidir
  /// si la persona debe completar su perfil o ir al inicio).
  Future<void> loadRemote(AppUser user) async {
    final remote = _remote;
    if (remote == null || user.role != UserRole.cliente) return;
    if (_remoteLoadedFor == user.id) return;
    try {
      final loaded = await remote.loadMyProfile(user);
      if (loaded != null) {
        _userId = user.id;
        _profile = loaded;
        _serverUsername = loaded.username;
        _remoteLoadedFor = user.id;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error al cargar el perfil: $e');
    }
  }

  void bind(AppUser? user) {
    _userId = user?.id;
    if (_remote != null) {
      if (user == null) {
        _profile = null;
        _remoteLoadedFor = null;
        _serverUsername = null;
      } else if (_remoteLoadedFor != user.id) {
        _profile = _blank(user);
        loadRemote(user);
      }
      notifyListeners();
      return;
    }
    if (user == null) {
      _profile = null;
    } else {
      final json = _store.readMap(StoreKeys.profile(user.id));
      _profile = json != null ? MusicProfile.fromJson(json) : _initialFor(user);
    }
    notifyListeners();
  }

  Future<void> save(MusicProfile next) async {
    final remote = _remote;
    if (remote != null) {
      try {
        final changed = next.username != _serverUsername;
        await remote.saveMyProfile(
          next,
          username: changed ? next.username : null,
          complete: next.setupDone,
        );
        if (changed) _serverUsername = next.username;
      } catch (e) {
        debugPrint('Error al guardar el perfil: $e');
        throw ProfileSaveException(SocialService.friendlyError(e));
      }
    }
    _profile = next;
    notifyListeners();
    final id = _userId;
    if (id != null && remote == null) {
      await _store.writeJson(StoreKeys.profile(id), next.toJson());
    }
  }

  Future<void> update(MusicProfile Function(MusicProfile current) change) =>
      save(change(profile));

  /// Toda cuenta empieza con el perfil vacío: la persona elige sus géneros,
  /// artistas y canciones reales.
  MusicProfile _initialFor(AppUser user) => _blank(user);

  MusicProfile _blank(AppUser? user) => MusicProfile(
        username: Formatters.suggestUsername(user?.name ?? ''),
        age: user?.ageAt(DateTime.now()) ?? 18,
        city: '',
        bio: '',
        genres: const [],
        artists: const [],
        songs: const [],
        favoriteGames: const [],
        difficulty: GameDifficulty.medium,
        musicService: null,
        setupDone: false,
      );
}
