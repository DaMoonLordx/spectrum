import 'package:flutter/material.dart';

import '../di/injector.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/welcome_page.dart';
import '../../features/client/presentation/pages/blocked_users_page.dart';
import '../../features/client/presentation/pages/music_preferences_page.dart';
import '../../features/client/presentation/pages/profile_setup_page.dart';
import '../../features/dashboard/presentation/pages/dashboard_shell.dart';
import '../../features/settings/presentation/pages/account_page.dart';
import '../../features/settings/presentation/pages/appearance_page.dart';
import '../../features/settings/presentation/pages/edit_profile_page.dart';
import '../../features/settings/presentation/pages/notifications_page.dart';
import '../../features/settings/presentation/pages/privacy_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import 'app_routes.dart';
import '../../features/auth/presentation/pages/music_intro_page.dart';
import '../storage/store_keys.dart';

class AppRouter {
  AppRouter._();

  static Duration get _duration => Injector.appearance.reduceMotion
      ? Duration.zero
      : const Duration(milliseconds: 350);

  /// Todas las rutas usan una transición de desvanecimiento (fade).
  /// Con "Reducir animaciones" activado, el cambio es instantáneo.
  static Route<T> fade<T>(Widget page, {RouteSettings? settings}) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: _duration,
      reverseTransitionDuration: _duration,
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      AppRoutes.welcome => const WelcomePage(),
      AppRoutes.login => const LoginPage(),
      AppRoutes.register => const RegisterPage(),
      AppRoutes.home => _home(),
      AppRoutes.profileSetup => _guarded(const ProfileSetupPage()),
      AppRoutes.settings => _guarded(const SettingsPage()),
      AppRoutes.editProfile => _guarded(const EditProfilePage()),
      AppRoutes.account => _guarded(const AccountPage()),
      AppRoutes.appearance => const AppearancePage(),
      AppRoutes.notifications => _guarded(const NotificationsPage()),
      AppRoutes.privacy => _guarded(const PrivacyPage()),
      AppRoutes.musicPreferences => _guarded(const MusicPreferencesPage()),
      AppRoutes.blockedUsers => _guarded(const BlockedUsersPage()),
      _ => const SplashPage(),
    };
    return fade<dynamic>(page, settings: settings);
  }

  /// Sin sesión no se puede entrar a pantallas privadas.
  static Widget _guarded(Widget page) =>
      Injector.authController.user == null ? const LoginPage() : page;

  /// Decide a dónde va la persona al entrar: sin sesión → login;
  /// cliente sin perfil musical → paso 2 de 3; en otro caso → dashboard.
  static Widget _home() {
    final user = Injector.authController.user;
    if (user == null) return const LoginPage();
    // Cuenta nueva: primero "Spectrum funciona con tu música" (se puede saltar).
    if (user.role == UserRole.cliente &&
        Injector.store.readMap(StoreKeys.musicIntro(user.email))?['pending'] == true) {
      return const MusicIntroPage();
    }
    if (user.role == UserRole.cliente && !Injector.profile.setupDone) {
      return const ProfileSetupPage();
    }
    return const DashboardShell();
  }
}

/// Navegación a pantallas con argumentos (mismo fade que el router).
class AppNav {
  AppNav._();

  /// Navegador de toda la app (para abrir pantallas desde una notificación).
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Abre una pantalla sin tener un BuildContext a la mano.
  static Future<T?> pushGlobal<T>(Widget page) async =>
      navigatorKey.currentState?.push<T>(AppRouter.fade<T>(page));

  static Future<T?> push<T>(BuildContext context, Widget page) =>
      Navigator.of(context).push<T>(AppRouter.fade<T>(page));
}
