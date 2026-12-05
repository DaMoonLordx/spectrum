import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/entities/dashboard_entities.dart';

/// Dashboard Admin: resumen + lista de usuarios (activar/desactivar/eliminar).
/// Los cambios se guardan: un usuario desactivado no puede iniciar sesión.
class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final _repo = Injector.dashboardRepository;

  List<ManagedUser> _users = [];
  bool _loading = true;
  UserRole? _roleFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _repo.getUsers();
      if (!mounted) return;
      setState(() {
        _users = data;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error al cargar usuarios: $e');
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('No se pudieron cargar los usuarios. Inténtalo de nuevo');
    }
  }

  bool _isSelf(ManagedUser u) => u.id == Injector.authController.user?.id;

  Future<void> _toggle(ManagedUser user) async {
    if (_isSelf(user)) {
      _snack('No puedes desactivar tu propia cuenta');
      return;
    }
    final next = !user.isActive;
    try {
      await _repo.setUserActive(user.id, next);
    } catch (e) {
      debugPrint('Error al cambiar estado: $e');
      if (mounted) _snack('No se pudo cambiar el estado de ${user.name}');
      return;
    }
    if (!mounted) return;
    setState(() {
      _users = [
        for (final u in _users)
          if (u.id == user.id) u.copyWith(isActive: next) else u,
      ];
    });
  }

  Future<void> _delete(ManagedUser user) async {
    if (_isSelf(user)) {
      _snack('No puedes eliminar tu propia cuenta');
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: '¿Eliminar usuario?',
      message: '${user.name} dejará de poder entrar a Spectrum.',
      confirmLabel: 'Eliminar',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteUser(user.id);
    } catch (e) {
      debugPrint('Error al eliminar usuario: $e');
      if (mounted) _snack('No se pudo eliminar a ${user.name}');
      return;
    }
    if (!mounted) return;
    setState(() => _users = _users.where((u) => u.id != user.id).toList());
    _snack('${user.name} fue eliminado');
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = _users.where((u) => u.isActive).length;
    final shown = _roleFilter == null
        ? _users
        : _users.where((u) => u.role == _roleFilter).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ScreenHeader(
            title: 'Panel de administración',
            subtitle: 'Gestiona usuarios y contenido',
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                    icon: Icons.group_outlined,
                    label: 'Usuarios',
                    value: '${_users.length}'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                    icon: Icons.verified_user_outlined,
                    label: 'Activos',
                    value: '$active'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ListenableBuilder(
                  listenable: Injector.triviaController,
                  builder: (_, _) => _StatTile(
                      icon: Icons.quiz_outlined,
                      label: 'Trivias',
                      value: '${Injector.triviaController.items.length}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                PillChip(
                  label: 'Todos',
                  selected: _roleFilter == null,
                  onTap: () => setState(() => _roleFilter = null),
                ),
                for (final r in UserRole.values) ...[
                  const SizedBox(width: 8),
                  PillChip(
                    label: r.label,
                    selected: _roleFilter == r,
                    onTap: () => setState(() => _roleFilter = r),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : shown.isEmpty
                    ? EmptyState(
                        icon: Icons.group_off_outlined,
                        title: 'No hay usuarios',
                        message: 'No hay cuentas con ese filtro.',
                        actionLabel: 'Recargar usuarios',
                        onAction: _load,
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.only(bottom: 16),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final user = shown[i];
                            return SpectrumCard(
                              radius: 18,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  UserAvatar(userId: user.id, name: user.name, size: 44),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _isSelf(user)
                                              ? '${user.name} (tú)'
                                              : user.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          '${user.role.label} · ${user.email}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: p.textMuted,
                                              fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: user.isActive,
                                    onChanged: (_) => _toggle(user),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar',
                                    icon: Icon(Icons.delete_outline,
                                        color: p.danger),
                                    onPressed: () => _delete(user),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SpectrumCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: p.accent, size: 22),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: p.highlight)),
          Text(label, style: TextStyle(color: p.textMuted, fontSize: 13)),
        ],
      ),
    );
  }
}
