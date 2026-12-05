/// Deployment configuration comes from `--dart-define`; nothing secret is
/// committed. The anon key is public by design, the service role key never
/// reaches the app.
class AppConfig {
  AppConfig._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'http://192.168.126.46:54321',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'local-anon-key',
  );
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.126.46:8080',
  );
  static const mapTilerKey = String.fromEnvironment(
    'MAPTILER_KEY',
    defaultValue: '',
  );
  static const inviteLinkBase = String.fromEnvironment(
    'INVITE_LINK_BASE_URL',
    defaultValue: 'https://invites.invalid',
  );

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      apiBaseUrl.isNotEmpty;

  static Uri get apiBase => Uri.parse(apiBaseUrl);
}
