import 'package:flutter/foundation.dart';

import '../../domain/entities/dashboard_entities.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// Cola de reportes del operador + historial de resoluciones.
/// Lo resuelto se guarda: al reabrir la app no vuelve a aparecer.
class ModerationController extends ChangeNotifier {
  ModerationController(this._repository) {
    load();
  }

  final DashboardRepository _repository;

  List<ModerationReport> _pending = [];
  List<ResolvedReport> _history = [];
  bool _isLoading = true;

  List<ModerationReport> get pending => List.unmodifiable(_pending);
  List<ResolvedReport> get history => List.unmodifiable(_history);
  bool get isLoading => _isLoading;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _pending = await _repository.getReports();
      _history = await _repository.getResolutions();
    } catch (_) {
      _pending = [];
      _history = [];
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> resolve(
    ModerationReport report, {
    required String action,
    required String notes,
    required String operatorName,
  }) async {
    final resolution = ResolvedReport(
      reportId: report.id,
      title: report.title,
      reportedUser: report.reportedUser,
      action: action,
      notes: notes.trim(),
      resolvedAt: DateTime.now(),
      resolvedBy: operatorName,
    );
    await _repository.resolveReport(resolution);
    _pending = _pending.where((r) => r.id != report.id).toList();
    _history = [resolution, ..._history];
    notifyListeners();
  }

  Future<void> dismiss(ModerationReport report,
          {required String operatorName}) =>
      resolve(
        report,
        action: 'Descartado',
        notes: '',
        operatorName: operatorName,
      );
}
