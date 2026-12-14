/// Configuración de Supabase inyectada en tiempo de compilación.
/// Se pasa con: --dart-define-from-file=env/supabase.json
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const String _legacyAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get publishableKey =>
      _publishableKey.isNotEmpty ? _publishableKey : _legacyAnonKey;

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}
