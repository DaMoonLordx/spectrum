import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/storage/local_store.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/entities/dashboard_entities.dart';
import 'mock_dashboard_repository.dart';

/// Dashboard con Supabase.
///
/// Ya conectado: administración de usuarios (listar, activar/desactivar,
/// eliminar). Lo demás (trivias, reportes, sugerencias) sigue usando los datos
/// locales de [MockDashboardRepository] hasta las siguientes entregas.
///
/// La seguridad no depende de la app: las políticas RLS y las funciones
/// `admin_set_user` / `admin_delete_user` verifican en el servidor que quien
/// llama sea administrador.
class SupabaseDashboardRepository extends MockDashboardRepository {
  SupabaseDashboardRepository(LocalStore store, this._client) : super(store);

  final sb.SupabaseClient _client;

  static UserRole _roleFrom(Object? value) => switch (value) {
        'administrador' => UserRole.admin,
        'operador' => UserRole.operador,
        _ => UserRole.cliente,
      };

  static String _roleToDb(UserRole role) => switch (role) {
        UserRole.admin => 'administrador',
        UserRole.operador => 'operador',
        UserRole.cliente => 'cliente',
      };

  @override
  Future<List<ManagedUser>> getUsers() async {
    final rows = await _client
        .from('profiles')
        .select('id, name, email, role, is_active')
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        ManagedUser(
          id: '${r['id']}',
          name: '${r['name']}',
          email: '${r['email']}',
          role: _roleFrom(r['role']),
          isActive: r['is_active'] == true,
        ),
    ];
  }

  @override
  Future<void> setUserActive(String id, bool active) async {
    // `admin_set_user` pide también el rol: se conserva el actual.
    final row =
        await _client.from('profiles').select('role').eq('id', id).single();
    await _client.rpc('admin_set_user', params: {
      'p_user': id,
      'p_active': active,
      'p_role': _roleToDb(_roleFrom(row['role'])),
    });
  }

  @override
  Future<void> deleteUser(String id) async {
    await _client.rpc('admin_delete_user', params: {'p_user': id});
  }

  // ------------------------------------------------------------- reportes
  // Reales: los crean las personas desde la app (perfil / feed) y los ven
  // operadores y administradores. El servidor revisa el permiso.

  static const _actionToDb = {
    'Advertir al usuario': 'advertencia',
    'Retirar publicación': 'retirada_contenido',
    'Suspender 7 días': 'suspension',
    'Sin infracción': 'sin_infraccion',
    'Descartado': 'sin_infraccion',
  };

  static const _dbToAction = {
    'advertencia': 'Advertir al usuario',
    'retirada_contenido': 'Retirar publicación',
    'suspension': 'Suspender 7 días',
    'sin_infraccion': 'Sin infracción',
  };

  static List<Map<String, dynamic>> _rows(Object? res) => res is List
      ? [for (final r in res) if (r is Map) Map<String, dynamic>.from(r)]
      : const [];

  @override
  Future<List<ModerationReport>> getReports() async {
    final res = await _client.rpc('admin_reports');
    return [
      for (final r in _rows(res))
        ModerationReport(
          id: '${r['id']}',
          title: '${r['title']}',
          reportedUser: '${r['reported_user']}',
          reason: '${r['reason']}',
        ),
    ];
  }

  @override
  Future<List<ResolvedReport>> getResolutions() async {
    final res = await _client.rpc('admin_resolutions');
    return [
      for (final r in _rows(res))
        ResolvedReport(
          reportId: '${r['report_id']}',
          title: '${r['title']}',
          reportedUser: '${r['reported_user']}',
          action: _dbToAction['${r['action']}'] ?? '${r['action']}',
          notes: '${r['notes'] ?? ''}',
          resolvedAt: DateTime.tryParse('${r['resolved_at']}')?.toLocal() ?? DateTime.now(),
          resolvedBy: '${r['resolved_by']}',
        ),
    ];
  }

  @override
  Future<void> resolveReport(ResolvedReport resolution) async {
    await _client.rpc('resolve_report', params: {
      'p_report': resolution.reportId,
      'p_action': _actionToDb[resolution.action] ?? 'sin_infraccion',
      'p_notes': resolution.notes,
    });
  }
}
