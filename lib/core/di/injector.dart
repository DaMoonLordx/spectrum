import '../../features/widget/home_widget_service.dart';
import '../../features/auth/data/repositories/mock_auth_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/client/data/social_service.dart';
import '../../features/client/presentation/controllers/chat_controller.dart';
import '../../features/client/presentation/controllers/discovery_controller.dart';
import '../../features/client/presentation/controllers/game_controller.dart';
import '../../features/client/presentation/controllers/profile_controller.dart';
import '../../features/dashboard/data/repositories/mock_dashboard_repository.dart';
import '../../features/dashboard/data/repositories/supabase_dashboard_repository.dart';
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/dashboard/presentation/controllers/moderation_controller.dart';
import '../../features/dashboard/presentation/controllers/trivia_controller.dart';
import '../../features/settings/presentation/controllers/appearance_controller.dart';
import '../../features/settings/presentation/controllers/user_settings_controller.dart';
import '../../features/music/data/deezer_audio.dart';
import '../../features/music/data/listenbrainz_api.dart';
import '../../features/notifications/inbox_page.dart';
import '../../features/notifications/notifications_controller.dart';
import '../notifications/local_notifier.dart';
import '../routes/app_router.dart';
import '../../features/music/data/spotify_api.dart';
import '../../features/music/presentation/lastfm_controller.dart';
import '../../features/music/presentation/preview_player.dart';
import '../../features/social/data/friends_service.dart';
import '../../features/social/presentation/social_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/repositories/supabase_auth_repository.dart';
import '../config/app_config.dart';
import '../storage/local_store.dart';
import '../services/avatar_controller.dart';

/// Inyección de dependencias manual y sencilla (sin paquetes externos).
///
/// Se llama a [init] una sola vez en `main()` antes de `runApp`.
class Injector {
  Injector._();

  static late final LocalStore store;
  static late final AuthRepository authRepository;
  static late final DashboardRepository dashboardRepository;
  static SocialService? social; // solo con Supabase
  static late final AvatarController avatars;

  /// Catálogo musical real (Spotify), audio de 30 s (Deezer) y reproductor.
  static late final SpotifyApi music;
  static late final DeezerAudio audio;
  static late final PreviewPlayer player;

  static late final AppearanceController appearance;
  static late final UserSettingsController userSettings;
  static late final ProfileController profile;
  static late final DiscoveryController discovery;
  static late final ChatController chat;
  static late final GameController games;
  static late final SocialController socialHub;
  static late final LastfmController lastfm;
  static late final HomeWidgetService homeWidget;
  static late final LocalNotifier notifier;
  static late final NotificationsController notifications;
  static late final TriviaController triviaController;
  static late final ModerationController moderation;
  static late final AuthController authController;

  static bool _initialized = false;
  static String? _boundUserId;

  static Future<void> init({LocalStore? customStore}) async {
    if (_initialized) return;
    store = customStore ?? await LocalStore.open();
    music = SpotifyApi();
    audio = DeezerAudio();
    player = PreviewPlayer(audio);

    if (AppConfig.isConfigured) {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      );
      authRepository = SupabaseAuthRepository(Supabase.instance.client);
      dashboardRepository =
          SupabaseDashboardRepository(store, Supabase.instance.client);
      social = SocialService(Supabase.instance.client);
    } else {
      authRepository = MockAuthRepository(store); // modo demostración
      dashboardRepository = MockDashboardRepository(store);
    }

    avatars = AvatarController(
        AppConfig.isConfigured ? Supabase.instance.client : null);

    appearance = AppearanceController(store);
    userSettings = UserSettingsController(store);
    profile = ProfileController(store, remote: social);
    discovery = DiscoveryController(dashboardRepository, store, remote: social);
    chat = ChatController(store, remote: social);
    // Conexiones y chat se avisan entre sí (modo real).
    discovery.onConnections = chat.registerConnections;
    chat.onActivity = discovery.refreshConnections;
    games = GameController(store);
    socialHub = SocialController(
      remote: AppConfig.isConfigured
          ? FriendsService(Supabase.instance.client)
          : null,
    );
    player.onListen = socialHub.recordListen;
    homeWidget = HomeWidgetService(socialHub);
    notifier = LocalNotifier()
      ..onTap = (_) => AppNav.pushGlobal(const InboxPage());
    await notifier.init();
    notifications = NotificationsController(
      notifier: notifier,
      settings: userSettings,
      games: games,
      chat: chat,
      social: socialHub,
      client: AppConfig.isConfigured ? Supabase.instance.client : null,
    );
    lastfm = LastfmController(
      ListenBrainzApi(),
      music,
      store,
      profile,
      remote: AppConfig.isConfigured
          ? FriendsService(Supabase.instance.client)
          : null,
    );
    triviaController = TriviaController(dashboardRepository);
    moderation = ModerationController(dashboardRepository);

    authController = AuthController(
      login: LoginUseCase(authRepository),
      register: RegisterUseCase(authRepository),
      logout: LogoutUseCase(authRepository),
      restoreSession: RestoreSessionUseCase(authRepository),
      changePassword: ChangePasswordUseCase(authRepository),
      updateName: UpdateNameUseCase(authRepository),
      deleteAccount: DeleteAccountUseCase(authRepository),
      recoverAccess: RecoverAccessUseCase(authRepository),
      repository: authRepository,
    );
    // Con Supabase, el perfil se descarga antes de decidir la pantalla inicial.
    authController.onSignedIn = profile.loadRemote;
    // Cada vez que cambia la persona con sesión, se cargan SUS datos.
    authController.addListener(_syncUser);
    _initialized = true;
  }

  static void _syncUser() {
    final user = authController.user;
    if (user?.id == _boundUserId) return;
    _boundUserId = user?.id;
    player.stop();
    userSettings.bind(user?.id);
    profile.bind(user);
    // En modo real, Descubrir y chat solo aplican a clientes.
    final socialId = (social != null && user?.role != UserRole.cliente)
        ? null
        : user?.id;
    discovery.bind(socialId);
    chat.bind(socialId);
    socialHub.bind(social != null && user?.role == UserRole.cliente ? user?.id : null);
    lastfm.bind(user?.role == UserRole.cliente ? user?.id : null);
    homeWidget.bind(social != null && user?.role == UserRole.cliente ? user?.id : null);
    notifications.bind(user?.role == UserRole.cliente ? user?.id : null);
    games.bind(user?.id);
    if (user?.role == UserRole.admin || user?.role == UserRole.operador) {
      moderation.load();
    }
  }
}
