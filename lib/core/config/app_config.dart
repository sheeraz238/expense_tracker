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

  static bool get hasCurrencyApiBaseUrl => currencyApiBaseUrl.trim().isNotEmpty;

  static bool get hasCurrencyApiKey => currencyApiKey.trim().isNotEmpty;
}
