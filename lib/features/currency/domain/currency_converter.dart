import '../../expenses/domain/expense_enums.dart';
import 'exchange_rates_snapshot.dart';

/// Pure Dart helper converting integer minor currency units using an
/// [ExchangeRatesSnapshot].
///
/// Same-currency conversions return the exact input integer without any
/// floating-point rounding. Cross-currency conversions round to the nearest
/// minor unit (`int`).
abstract final class CurrencyConverter {
  /// Converts [amountMinor] from [from] to [to] using [rates].
  ///
  /// Returns `null` if [rates] is `null` or missing a valid positive rate for
  /// either currency.
  static int? convertMinor({
    required int amountMinor,
    required CurrencyCode from,
    required CurrencyCode to,
    required ExchangeRatesSnapshot? rates,
  }) {
    if (from == to) {
      return amountMinor;
    }
    if (rates == null) {
      return null;
    }

    final fromRate = rates.rateFor(from);
    final toRate = rates.rateFor(to);
    if (fromRate == null || toRate == null) {
      return null;
    }

    // All v1 currencies use 2 minor decimals, so scaling by (toRate / fromRate)
    // converts directly from source minor units to target minor units.
    final converted = amountMinor * (toRate / fromRate);
    if (!converted.isFinite) {
      return null;
    }
    return converted.round();
  }
}
