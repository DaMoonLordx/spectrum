import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Fotos de perfil, guardadas en Supabase Storage (bucket público "avatars").
///
/// Cada persona guarda su foto en `<id>/avatar.jpg`. Como la dirección es
/// siempre la misma para esa persona, cualquier pantalla puede mostrar la foto
/// de cualquiera con solo su id. Sin Supabase (modo demostración) no hay fotos.
class AvatarController extends ChangeNotifier {
  AvatarController(this._client);

  final sb.SupabaseClient? _client;

  static const _bucket = 'avatars';
  static const _file = 'avatar.jpg';

  final Map<String, int> _version = {}; // para refrescar la foto al cambiarla
  final Set<String> _missing = {}; // quienes no tienen foto (en esta sesión)

  bool get isAvailable => _client != null;

  /// Dirección de la foto de [userId], o null si no se sabe que tenga.
  String? urlFor(String? userId) {
    final c = _client;
    if (c == null || userId == null || userId.isEmpty || _missing.contains(userId)) {
      return null;
    }
    final base = c.storage.from(_bucket).getPublicUrl('$userId/$_file');
    final v = _version[userId];
    return v == null ? base : '$base?v=$v';
  }

  /// Se llama cuando la dirección dio error (esa persona no tiene foto): así
  /// no se vuelve a pedir una y otra vez.
  void markMissing(String userId) => _missing.add(userId);

  /// Sube (o reemplaza) la foto de [userId].
  Future<void> upload(String userId, Uint8List bytes, String mime) async {
    final c = _client;
    if (c == null) throw StateError('Las fotos necesitan Supabase');
    await c.storage.from(_bucket).uploadBinary(
          '$userId/$_file',
          bytes,
          fileOptions: sb.FileOptions(
            contentType: mime,
            upsert: true,
            cacheControl: '300',
          ),
        );
    _missing.remove(userId);
    _version[userId] = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
  }

  Future<void> remove(String userId) async {
    final c = _client;
    if (c == null) return;
    await c.storage.from(_bucket).remove(['$userId/$_file']);
    _missing.add(userId);
    _version.remove(userId);
    notifyListeners();
  }
}
