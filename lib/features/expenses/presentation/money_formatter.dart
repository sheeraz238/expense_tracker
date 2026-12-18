import 'package:intl/intl.dart';

import '../domain/expense_enums.dart';

/// Presentation-layer formatter converting `int` minor units to display strings.
///
/// Never uses `double` for money storage or arithmetic.
abstract final class MoneyFormatter {
  static final NumberFormat _wholeGrouping = NumberFormat.decimalPattern('en');

  /// Formats [amountMinor] (e.g., `1250`) as `"$12.50"` or `"Rs 250.00"`.
  static String format(int amountMinor, CurrencyCode currency) {
    final isNegative = amountMinor < 0;
    final absMinor = amountMinor.abs();
    final whole = absMinor ~/ 100;
    final cents = absMinor % 100;
    final wholeText = _wholeGrouping.format(whole);
    final centsText = cents.toString().padLeft(2, '0');
    final sign = isNegative ? '-' : '';
    return '$sign${currency.symbol}$wholeText.$centsText';
  }

  /// Formats [amountMinor] as a plain decimal string for text fields (`"12.50"`).
  static String toInputString(int amountMinor) {
    final absMinor = amountMinor.abs();
    final whole = absMinor ~/ 100;
    final cents = absMinor % 100;
    return '$whole.${cents.toString().padLeft(2, '0')}';
  }
}
