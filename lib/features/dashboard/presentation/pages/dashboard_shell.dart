import '../../../widget/widget_prompt.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/spectrum_nav_bar.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../client/presentation/pages/client_home_page.dart';
import '../../../client/presentation/pages/client_profile_page.dart';
import '../../../client/presentation/pages/connections_page.dart';
import '../../../client/presentation/pages/explore_page.dart';
import '../../../client/presentation/pages/games_page.dart';
import '../../../social/presentation/friends_page.dart';
import 'admin_dashboard_page.dart';
import 'create_trivia_form_page.dart';
import 'operator_dashboard_page.dart';
import 'operator_history_page.dart';
import 'trivia_list_page.dart';

class _TabItem {
  const _TabItem(this.label, this.icon, this.page);

  final String label;
  final IconData icon;
  final Widget page;
}

/// Cada rol ve SOLO sus pantallas. Si agregas un rol o una pestaña,
/// es el único lugar que hay que tocar.
List<_TabItem> _tabsFor(UserRole role) => switch (role) {
      UserRole.admin => const [
          _TabItem('Usuarios', Icons.group_outlined, AdminDashboardPage()),
          _TabItem('Reportes', Icons.shield_outlined, OperatorDashboardPage()),
          _TabItem('Historial', Icons.history, OperatorHistoryPage()),
          _TabItem('Trivias', Icons.list_alt_outlined, TriviaListPage()),
          _TabItem('Nueva', Icons.quiz_outlined, CreateTriviaFormPage()),
        ],
      UserRole.cliente => const [
          _TabItem('Inicio', Icons.graphic_eq, ClientHomePage()),
          _TabItem('Explorar', Icons.explore_outlined, ExplorePage()),
          _TabItem('Juegos', Icons.sports_esports_outlined, GamesPage()),
          _TabItem('Chats', Icons.chat_bubble_outline, ConnectionsPage()),
          _TabItem('Amigos', Icons.people_outline, FriendsPage()),
          _TabItem('Perfil', Icons.person_outline, ClientProfilePage()),
        ],
      UserRole.operador => const [
          _TabItem('Reportes', Icons.shield_outlined, OperatorDashboardPage()),
          _TabItem('Historial', Icons.history, OperatorHistoryPage()),
        ],
    };

class DashboardShell extends StatefulWidget {
  const DashboardShell({super.key});

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  final _auth = Injector.authController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Tarjeta "pon el widget en tu pantalla" (solo clientes, Android, con calma).
    if (_auth.user?.role == UserRole.cliente) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) maybeShowWidgetPrompt(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.user;
    final role = user?.role ?? UserRole.cliente;
    final tabs = _tabsFor(role);
    final isClient = role == UserRole.cliente;

    return Scaffold(
      // El cliente tiene encabezados propios en cada pestaña.
      appBar: isClient
          ? null
          : AppBar(
              title: Text(
                'Hola, ${(user?.name ?? 'invitado').split(' ').first}',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              actions: [
                IconButton(
                  tooltip: 'Ajustes',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.settings),
                ),
                IconButton(
                  tooltip: 'Cerrar sesión',
                  icon: const Icon(Icons.logout),
                  onPressed: () => confirmAndSignOut(context),
                ),
              ],
            ),
      body: GradientBackground(
        child: SafeArea(
          bottom: false,
          // IndexedStack conserva el estado de cada pestaña al cambiar.
          child: IndexedStack(
            index: _index,
            children: [for (final tab in tabs) tab.page],
          ),
        ),
      ),
      bottomNavigationBar: tabs.length < 2
          ? null
          : SpectrumNavBar(
              index: _index,
              onChanged: (i) => setState(() => _index = i),
              items: [for (final t in tabs) NavItem(t.label, t.icon)],
            ),
    );
  }
}
