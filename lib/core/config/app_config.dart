/// Compile-time environment configuration passed via `--dart-define-from-file`.
///
/// Never hardcode API keys or secrets in source control.
abstract final class AppConfig {
  static const String currencyApiBaseUrl = String.fromEnvironment(
    'CURRENCY_API_BASE_URL',
  );

  static const String currencyApiKey = String.fromEnvironment(
    'CURRENCY_API_KEY',
  );

  /// Supabase project URL supplied via `--dart-define-from-file=.env.json`.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Supabase public anon key (never a secret or `service_role` key).
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Whether both Supabase compile-time values are available.
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get hasCurrencyApiBaseUrl => currencyApiBaseUrl.trim().isNotEmpty;

  static bool get hasCurrencyApiKey => currencyApiKey.trim().isNotEmpty;

  /// Whether the FX API can be called at all in this build.
  ///
  /// API keys are optional for compatible endpoints; only the base URL is
  /// required.
  static bool get isCurrencyApiConfigured => hasCurrencyApiBaseUrl;
}
