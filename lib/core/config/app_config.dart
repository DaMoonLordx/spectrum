/// Claves de Supabase. NO van escritas en el código: se pasan al compilar:
///
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=eyJ...
///
/// La clave "anon" es pública por diseño (la seguridad la dan las políticas RLS).
/// NUNCA pongas la clave "service_role" en la app.
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Si faltan las claves, la app corre en modo demostración (datos locales).
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Claves de TU app de Spotify (developer.spotify.com → Dashboard).
  /// También se pasan al compilar (ver SPOTIFY.md):
  ///
  ///   --dart-define=SPOTIFY_CLIENT_ID=... --dart-define=SPOTIFY_CLIENT_SECRET=...
  ///
  /// Las personas que usan Spectrum NO inician sesión en Spotify: la app pide
  /// el catálogo con sus propias claves (flujo "Client Credentials").
  static const String spotifyClientId =
      String.fromEnvironment('SPOTIFY_CLIENT_ID');
  static const String spotifyClientSecret =
      String.fromEnvironment('SPOTIFY_CLIENT_SECRET');

  static bool get isSpotifyConfigured =>
      spotifyClientId.isNotEmpty && spotifyClientSecret.isNotEmpty;
}
