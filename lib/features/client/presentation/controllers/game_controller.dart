import 'package:flutter/foundation.dart';

import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/client_entities.dart';

/// Resultado de terminar una partida.
class GameOutcome {
  const GameOutcome({required this.isRecord, required this.previousBest});

  final bool isRecord;
  final int previousBest;
}

/// Récords y racha de los minijuegos (por cuenta).
class GameController extends ChangeNotifier {
  GameController(this._store);

  final LocalStore _store;
  String? _userId;
  GameStats _stats = const GameStats();

  /// Preguntas acertadas hace poco (id -> milisegundos). No vuelven a sumar
  /// puntos durante [seenDays] días.
  static const int seenDays = 7;
  Map<String, int> _seen = {};

  GameStats get stats => _stats;
  int get totalRecord => _stats.totalRecord;

  /// Puntos acumulados en este dispositivo (sin servidor).
  int get localTotalPoints => _stats.totalPoints;
  int bestOf(GameType type) => _stats.bestOf(type);

  /// ¿Ya jugó hoy? (para el recordatorio de racha).
  bool get playedToday => _stats.lastDay == Formatters.dayKey(DateTime.now());

  /// La racha solo cuenta si jugaste hoy o ayer.
  int get streak {
    final last = _stats.lastDay;
    if (last == null) return 0;
    final now = DateTime.now();
    final today = Formatters.dayKey(now);
    final yesterday = Formatters.dayKey(now.subtract(const Duration(days: 1)));
    return (last == today || last == yesterday) ? _stats.streak : 0;
  }

  /// Ids de preguntas que todavía no deberían repetirse.
  Set<String> get seenIds {
    final limit = DateTime.now()
        .subtract(const Duration(days: seenDays))
        .millisecondsSinceEpoch;
    return {for (final e in _seen.entries) if (e.value > limit) e.key};
  }

  /// Cuántas de [ids] son nuevas (suman puntos).
  int newCount(Iterable<String> ids) {
    final seen = seenIds;
    return ids.toSet().where((id) => !seen.contains(id)).length;
  }

  /// Marca preguntas como acertadas (para no repetirlas ni pagarlas otra vez).
  void markSeen(Iterable<String> ids) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final keep = DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch;
    final seen = seenIds;
    _seen = {
      for (final e in _seen.entries) if (e.value > keep) e.key: e.value,
    };
    for (final id in ids) {
      // Si seguía vigente, no se renueva (igual que en el servidor).
      if (!seen.contains(id)) _seen[id] = now;
    }
    final uid = _userId;
    if (uid != null) _store.writeJson(StoreKeys.seenQuestions(uid), _seen);
  }

  void bind(String? userId) {
    _userId = userId;
    _seen = {};
    if (userId != null) {
      final raw = _store.readMap(StoreKeys.seenQuestions(userId));
      if (raw != null) {
        _seen = {
          for (final e in raw.entries)
            if (e.value is num) e.key: (e.value as num).toInt(),
        };
      }
    }
    if (userId == null) {
      _stats = const GameStats();
    } else {
      final json = _store.readMap(StoreKeys.games(userId));
      if (json != null) {
        _stats = GameStats.fromJson(json);
      } else {
        _stats = const GameStats();
      }
    }
    notifyListeners();
  }

  GameOutcome finish(GameType type, int score) {
    final previous = _stats.bestOf(type);
    final isRecord = score > previous;
    final best = Map<String, int>.from(_stats.best);
    if (isRecord) best[type.name] = score;

    final now = DateTime.now();
    final today = Formatters.dayKey(now);
    final yesterday = Formatters.dayKey(now.subtract(const Duration(days: 1)));
    final last = _stats.lastDay;
    int newStreak;
    if (last == today) {
      newStreak = _stats.streak < 1 ? 1 : _stats.streak;
    } else if (last == yesterday) {
      newStreak = _stats.streak + 1;
    } else {
      newStreak = 1;
    }

    _stats = _stats.copyWith(
      best: best,
      streak: newStreak,
      lastDay: today,
      gamesPlayed: _stats.gamesPlayed + 1,
      totalPoints: _stats.totalPoints + score,
    );
    notifyListeners();
    final id = _userId;
    if (id != null) _store.writeJson(StoreKeys.games(id), _stats.toJson());
    return GameOutcome(isRecord: isRecord, previousBest: previous);
  }
}
