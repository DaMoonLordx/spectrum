/// Todas las claves de persistencia en un solo lugar.
class StoreKeys {
  StoreKeys._();

  // Globales
  static const String authAccounts = 'auth.accounts';
  static const String authSession = 'auth.session';
  static const String adminUsersState = 'admin.users_state';
  static const String trivias = 'content.trivias';
  static const String resolutions = 'moderation.resolutions';
  static const String appearance = 'device.appearance';
  static const String legalAccepted = 'device.legal_accepted';

  /// Pantalla "conecta tu música": se muestra una vez al crear una cuenta nueva.
  static String musicIntro(String email) => 'device.music_intro.${email.trim().toLowerCase()}';

  /// Tarjeta "pon el widget": {state: later|done, at: ms, count: veces pospuesta}.
  static const String widgetPrompt = 'device.widget_prompt';

  // Por usuario
  static String profile(String uid) => 'user.$uid.profile';
  static String settings(String uid) => 'user.$uid.settings';
  static String discovery(String uid) => 'user.$uid.discovery';
  static String chat(String uid) => 'user.$uid.chat';
  static String games(String uid) => 'user.$uid.games';
  static String lastfm(String uid) => 'user.$uid.lastfm';
  static String seenQuestions(String uid) => 'user.$uid.seen_questions';

  static List<String> userKeys(String uid) =>
      [profile(uid), settings(uid), discovery(uid), chat(uid), games(uid), lastfm(uid), seenQuestions(uid)];
}
