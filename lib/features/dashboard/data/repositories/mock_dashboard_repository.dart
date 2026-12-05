import '../../../../core/storage/local_store.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/entities/dashboard_entities.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// Datos de demostración con persistencia local: las trivias, las
/// resoluciones de reportes y el estado de los usuarios se conservan al
/// cerrar la app.
class MockDashboardRepository implements DashboardRepository {
  MockDashboardRepository(this._store);

  final LocalStore _store;
  static const _delay = Duration(milliseconds: 500);

  static const List<TriviaQuestion> _defaultTrivias = [
    TriviaQuestion(
      id: 't1',
      question:
          '¿Qué instrumento produce sonido al golpear cuerdas con pequeños martillos?',
      options: ['Violín', 'Piano', 'Arpa', 'Guitarra'],
      correctIndex: 1,
      difficulty: 'Fácil',
    ),
    TriviaQuestion(
      id: 't2',
      question: '¿Cuántas cuerdas tiene una guitarra clásica estándar?',
      options: ['4', '5', '6', '7'],
      correctIndex: 2,
      difficulty: 'Fácil',
    ),
  ];

  static const List<ModerationReport> _allReports = [
    ModerationReport(
      id: 'r1',
      title: 'Mensaje ofensivo en chat',
      reportedUser: 'user_482',
      reason: 'Lenguaje agresivo hacia otra persona.',
    ),
    ModerationReport(
      id: 'r2',
      title: 'Perfil con foto sospechosa',
      reportedUser: 'user_117',
      reason: 'Posible suplantación de identidad.',
    ),
    ModerationReport(
      id: 'r3',
      title: 'Spam en conversaciones',
      reportedUser: 'user_903',
      reason: 'Envía enlaces repetidos a varias personas.',
    ),
  ];

  // ---------------------------------------------------------------- Cliente

  /// Sin servidor no hay personas reales que sugerir: ya no se inventan
  /// perfiles. Las sugerencias vienen de Supabase (`discover_candidates`).
  @override
  Future<List<MusicMatch>> getMatches() async => const [];

  // ------------------------------------------------------------------ Admin

  Set<String> _stateSet(String field) {
    final list = _store.readMap(StoreKeys.adminUsersState)?[field];
    if (list is! List) return <String>{};
    return list.map((e) => '$e').toSet();
  }

  Future<void> _saveState(Set<String> disabled, Set<String> deleted) =>
      _store.writeJson(StoreKeys.adminUsersState, {
        'disabled': disabled.toList(),
        'deleted': deleted.toList(),
      });

  @override
  Future<List<ManagedUser>> getUsers() async {
    await Future<void>.delayed(_delay);
    final disabled = _stateSet('disabled');
    final deleted = _stateSet('deleted');
    final accounts = _store.readMapList(StoreKeys.authAccounts) ?? const [];
    return [
      for (final a in accounts)
        if (!deleted.contains('${a['id']}'))
          ManagedUser(
            id: '${a['id']}',
            name: '${a['name']}',
            email: '${a['email']}',
            role: UserRole.fromName(a['role']),
            isActive: !disabled.contains('${a['id']}'),
          ),
    ];
  }

  @override
  Future<void> setUserActive(String id, bool active) async {
    final disabled = _stateSet('disabled');
    if (active) {
      disabled.remove(id);
    } else {
      disabled.add(id);
    }
    await _saveState(disabled, _stateSet('deleted'));
  }

  @override
  Future<void> deleteUser(String id) async {
    final deleted = _stateSet('deleted')..add(id);
    await _saveState(_stateSet('disabled'), deleted);
  }

  @override
  Future<List<TriviaQuestion>> getTrivias() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final stored = _store.readMapList(StoreKeys.trivias);
    if (stored == null) return List.of(_defaultTrivias);
    return stored
        .map(TriviaQuestion.tryFromJson)
        .whereType<TriviaQuestion>()
        .toList();
  }

  Future<void> _saveTrivias(List<TriviaQuestion> list) => _store.writeJson(
      StoreKeys.trivias, list.map((t) => t.toJson()).toList());

  @override
  Future<void> addTrivia(TriviaQuestion trivia) async {
    final current = await getTrivias();
    await _saveTrivias([trivia, ...current]);
  }

  @override
  Future<void> deleteTrivia(String id) async {
    final current = await getTrivias();
    await _saveTrivias(current.where((t) => t.id != id).toList());
  }

  // --------------------------------------------------------------- Operador

  @override
  Future<List<ResolvedReport>> getResolutions() async {
    final stored = _store.readMapList(StoreKeys.resolutions) ?? const [];
    return stored.map(ResolvedReport.fromJson).toList();
  }

  @override
  Future<List<ModerationReport>> getReports() async {
    await Future<void>.delayed(_delay);
    final done = (await getResolutions()).map((r) => r.reportId).toSet();
    return _allReports.where((r) => !done.contains(r.id)).toList();
  }

  @override
  Future<void> resolveReport(ResolvedReport resolution) async {
    final current = await getResolutions();
    await _store.writeJson(
      StoreKeys.resolutions,
      [resolution, ...current].map((r) => r.toJson()).toList(),
    );
  }
}
