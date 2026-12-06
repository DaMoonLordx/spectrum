/// Clase que centraliza todas las rutas de navegación de la aplicación.
///
/// Definir las rutas en un único lugar facilita el mantenimiento,
/// evita errores por escribir mal los nombres y permite reutilizarlas
/// en cualquier parte del proyecto.
class AppRoutes {
  // Constructor privado para impedir la creación de instancias.
  AppRoutes._();

  /// Pantalla inicial al abrir la aplicación.
  static const String splash = '/';

  /// Pantalla de bienvenida.
  static const String welcome = '/welcome';

  /// Pantalla de inicio de sesión.
  static const String login = '/login';

  /// Pantalla de registro de nuevos usuarios.
  static const String register = '/register';

  /// Pantalla principal de la aplicación.
  static const String home = '/home';

  /// Pantalla para completar la configuración inicial del perfil.
  static const String profileSetup = '/profile-setup';

  // =========================
  // Configuración (Settings)
  // =========================

  /// Menú principal de configuración.
  static const String settings = '/settings';

  /// Edición de datos del perfil.
  static const String editProfile = '/settings/edit-profile';

  /// Configuración de cuenta.
  static const String account = '/settings/account';

  /// Personalización de apariencia (tema, colores, etc.).
  static const String appearance = '/settings/appearance';

  /// Configuración de notificaciones.
  static const String notifications = '/settings/notifications';

  /// Opciones de privacidad.
  static const String privacy = '/settings/privacy';

  /// Preferencias musicales del usuario.
  static const String musicPreferences = '/settings/music';

  /// Lista de usuarios bloqueados.
  static const String blockedUsers = '/settings/blocked';
}
