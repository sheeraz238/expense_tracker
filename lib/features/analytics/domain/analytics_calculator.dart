import '../../currency/domain/currency_converter.dart';
import '../../currency/domain/exchange_rates_snapshot.dart';
import '../../expenses/domain/expense.dart';
import '../../expenses/domain/expense_enums.dart';

/// Per-category spending total in the selected base currency.
///
/// [percentage] is an integer share (0-100) allocated so all categories in a
/// non-empty summary sum to exactly 100.
class CategorySpending {
  const CategorySpending({
    required this.category,
    required this.amountMinor,
    required this.percentage,
  });

  final ExpenseCategory category;
  final int amountMinor;
  final int percentage;
}

/// Pure Dart analytics summary for one calendar month and base currency.
class AnalyticsSummary {
  const AnalyticsSummary({
    required this.year,
    required this.month,
    required this.currency,
    required this.totalSpentMinor,
    required this.expenseCount,
    required this.skippedUnconvertedCount,
    required this.categories,
  });

  final int year;
  final int month;
  final CurrencyCode currency;
  final int totalSpentMinor;

  /// All non-deleted expenses in the selected month, including skipped ones.
  final int expenseCount;

  /// Expenses excluded because a currency rate was unavailable.
  final int skippedUnconvertedCount;

  /// Categories sorted descending by [CategorySpending.amountMinor].
  final List<CategorySpending> categories;

  int get convertedExpenseCount => expenseCount - skippedUnconvertedCount;

  bool get hasExpenses => expenseCount > 0;

  bool get hasConvertibleSpending => totalSpentMinor > 0;
}

/// Aggregates monthly spending for Analytics without ever raw-summing
/// different currencies.
abstract final class AnalyticsCalculator {
  static AnalyticsSummary calculate({
    required int year,
    required int month,
    required CurrencyCode baseCurrency,
    required List<Expense> expenses,
    ExchangeRatesSnapshot? rates,
  }) {
    final totalsByCategory = <ExpenseCategory, int>{};
    var totalSpentMinor = 0;
    var expenseCount = 0;
    var skippedUnconvertedCount = 0;

    for (final expense in expenses) {
      if (expense.isDeleted) {
        continue;
      }
      if (expense.expenseDate.year != year ||
          expense.expenseDate.month != month) {
        continue;
      }

      expenseCount++;

      final converted = CurrencyConverter.convertMinor(
        amountMinor: expense.amountMinor,
        from: expense.currency,
        to: baseCurrency,
        rates: rates,
      );

      if (converted == null) {
        skippedUnconvertedCount++;
        continue;
      }

      totalSpentMinor += converted;
      totalsByCategory.update(
        expense.category,
        (value) => value + converted,
        ifAbsent: () => converted,
      );
    }

    final sortedTotals =
        totalsByCategory.entries
            .where((entry) => entry.value > 0)
            .toList(growable: false)
          ..sort((a, b) {
            final amountCompare = b.value.compareTo(a.value);
            if (amountCompare != 0) {
              return amountCompare;
            }
            return a.key.index.compareTo(b.key.index);
          });

    final percentages = _allocatePercentages(
      sortedTotals.map((entry) => entry.value).toList(growable: false),
      totalSpentMinor,
    );

    final categories = List<CategorySpending>.generate(
      sortedTotals.length,
      (index) => CategorySpending(
        category: sortedTotals[index].key,
        amountMinor: sortedTotals[index].value,
        percentage: percentages[index],
      ),
      growable: false,
    );

    return AnalyticsSummary(
      year: year,
      month: month,
      currency: baseCurrency,
      totalSpentMinor: totalSpentMinor,
      expenseCount: expenseCount,
      skippedUnconvertedCount: skippedUnconvertedCount,
      categories: List.unmodifiable(categories),
    );
  }

  /// Allocates integer percentages summing to exactly 100 using the largest
  /// remainder method so displayed category shares never lose or gain a point.
  static List<int> _allocatePercentages(List<int> amounts, int total) {
    if (total <= 0 || amounts.isEmpty) {
      return List<int>.filled(amounts.length, 0);
    }

    final floors = List<int>.filled(amounts.length, 0);
    final remainders = List<int>.filled(amounts.length, 0);
    var allocated = 0;

    for (var index = 0; index < amounts.length; index++) {
      final numerator = amounts[index] * 100;
      floors[index] = numerator ~/ total;
      remainders[index] = numerator % total;
      allocated += floors[index];
    }

    var remaining = 100 - allocated;
    final order = List<int>.generate(amounts.length, (index) => index)
      ..sort((a, b) {
        final remainderCompare = remainders[b].compareTo(remainders[a]);
        if (remainderCompare != 0) {
          return remainderCompare;
        }
        final amountCompare = amounts[b].compareTo(amounts[a]);
        if (amountCompare != 0) {
          return amountCompare;
        }
        return a.compareTo(b);
      });

    for (final index in order) {
      if (remaining <= 0) {
        break;
      }
      floors[index] += 1;
      remaining--;
    }

    return floors;
  }
}
