import '../../expenses/domain/expense_enums.dart';

/// Immutable snapshot of exchange rates relative to [baseCurrency].
///
/// Each entry in [rates] represents how many units of that currency equal
/// 1 unit of [baseCurrency] (for example, if `baseCurrency == USD`,
/// `rates[CurrencyCode.PKR] == 278.5`).
///
/// Pure Dart only.
class ExchangeRatesSnapshot {
  ExchangeRatesSnapshot({
    required this.baseCurrency,
    required Map<CurrencyCode, double> rates,
    required this.lastFetchedAt,
    required this.isFromCache,
  }) : rates = Map.unmodifiable(rates);

  final CurrencyCode baseCurrency;
  final Map<CurrencyCode, double> rates;
  final DateTime lastFetchedAt;
  final bool isFromCache;

  /// Returns whether [rates] contains a positive, finite rate for [code].
  bool hasRate(CurrencyCode code) {
    if (code == baseCurrency) {
      return true;
    }
    final rate = rates[code];
    return rate != null && rate.isFinite && rate > 0;
  }

  /// Returns the effective rate relative to [baseCurrency] (`1.0` for base).
  double? rateFor(CurrencyCode code) {
    if (code == baseCurrency) {
      return 1.0;
    }
    final rate = rates[code];
    if (rate == null || !rate.isFinite || rate <= 0) {
      return null;
    }
    return rate;
  }
}
