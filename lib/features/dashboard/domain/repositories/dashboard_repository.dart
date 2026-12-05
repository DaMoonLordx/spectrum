import '../entities/dashboard_entities.dart';

abstract class DashboardRepository {
  // Cliente
  Future<List<MusicMatch>> getMatches();

  // Admin
  Future<List<ManagedUser>> getUsers();
  Future<void> setUserActive(String id, bool active);
  Future<void> deleteUser(String id);
  Future<List<TriviaQuestion>> getTrivias();
  Future<void> addTrivia(TriviaQuestion trivia);
  Future<void> deleteTrivia(String id);

  // Operador
  /// Reportes que todavía no se han moderado.
  Future<List<ModerationReport>> getReports();
  Future<List<ResolvedReport>> getResolutions();
  Future<void> resolveReport(ResolvedReport resolution);
}
