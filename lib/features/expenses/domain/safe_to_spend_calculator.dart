import '../../currency/domain/currency_converter.dart';
import '../../currency/domain/exchange_rates_snapshot.dart';
import 'budget.dart';
import 'expense.dart';
import 'expense_enums.dart';

/// Immutable output produced by [SafeToSpendCalculator.calculate].
///
/// All monetary values are stored in integer minor units of [currency].
/// Pure Dart only.
class SafeToSpendSummary {
  const SafeToSpendSummary({
    required this.currency,
    required this.monthlyLimitMinor,
    required this.spentThisMonthMinor,
    required this.remainingMinor,
    required this.remainingDaysInclusive,
    required this.dailySafeMinor,
    required this.isOverBudget,
    required this.missingRateCount,
  });

  final CurrencyCode currency;
  final int monthlyLimitMinor;
  final int spentThisMonthMinor;
  final int remainingMinor;
  final int remainingDaysInclusive;
  final int dailySafeMinor;
  final bool isOverBudget;
  final int missingRateCount;
}

/// Pure Dart calculator for the Safe-to-Spend Today card.
///
/// Sums active expenses for the current month in [Budget.currency] using
/// [CurrencyConverter], tracks any expenses skipped due to missing exchange
/// rates, and splits remaining budget across remaining days in the month
/// (inclusive of today, always `>= 1`).
abstract final class SafeToSpendCalculator {
  static SafeToSpendSummary calculate({
    required Budget budget,
    required List<Expense> expenses,
    required DateTime now,
    ExchangeRatesSnapshot? rates,
  }) {
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final remainingDaysInclusive = (daysInMonth - now.day + 1).clamp(
      1,
      daysInMonth,
    );

    var spentThisMonthMinor = 0;
    var missingRateCount = 0;

    for (final expense in expenses) {
      if (expense.isDeleted) {
        continue;
      }
      if (expense.expenseDate.year != now.year ||
          expense.expenseDate.month != now.month) {
        continue;
      }

      final converted = CurrencyConverter.convertMinor(
        amountMinor: expense.amountMinor,
        from: expense.currency,
        to: budget.currency,
        rates: rates,
      );

      if (converted == null) {
        missingRateCount++;
        continue;
      }

      spentThisMonthMinor += converted;
    }

    final remainingMinor = budget.limitMinor - spentThisMonthMinor;
    final isOverBudget = budget.limitMinor > 0 && remainingMinor < 0;
    final dailySafeMinor = (budget.limitMinor <= 0 || remainingMinor <= 0)
        ? 0
        : (remainingMinor ~/ remainingDaysInclusive);

    return SafeToSpendSummary(
      currency: budget.currency,
      monthlyLimitMinor: budget.limitMinor,
      spentThisMonthMinor: spentThisMonthMinor,
      remainingMinor: remainingMinor,
      remainingDaysInclusive: remainingDaysInclusive,
      dailySafeMinor: dailySafeMinor,
      isOverBudget: isOverBudget,
      missingRateCount: missingRateCount,
    );
  }
}
