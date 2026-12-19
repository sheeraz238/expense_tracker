import '../../expenses/domain/expense_enums.dart';
import 'exchange_rates_snapshot.dart';

/// Contract for loading exchange rates with offline cache fallback.
///
/// Pure Dart only.
abstract class CurrencyRepository {
  /// Returns exchange rates for [baseCurrency].
  ///
  /// Uses a local cache when fresh (or as a fallback when offline/failing).
  /// When [forceRefresh] is `true`, attempts a remote fetch before falling
  /// back to cache.
  Future<ExchangeRatesSnapshot> getRates({
    required CurrencyCode baseCurrency,
    bool forceRefresh = false,
  });
}
