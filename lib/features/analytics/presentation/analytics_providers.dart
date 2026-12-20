import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../currency/presentation/currency_providers.dart';
import '../../expenses/domain/expense.dart';
import '../../expenses/presentation/expense_providers.dart';
import '../domain/analytics_calculator.dart';

/// Injectable clock so Analytics month navigation is deterministic in tests.
final analyticsClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Selected month for the Analytics screen, normalized to the first day.
final analyticsMonthProvider =
    NotifierProvider<AnalyticsMonthController, DateTime>(
      AnalyticsMonthController.new,
    );

class AnalyticsMonthController extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = ref.watch(analyticsClockProvider)();
    return DateTime(now.year, now.month);
  }

  void previousMonth() {
    state = DateTime(state.year, state.month - 1);
  }

  void nextMonth() {
    final now = ref.read(analyticsClockProvider)();
    final currentMonth = DateTime(now.year, now.month);
    final next = DateTime(state.year, state.month + 1);
    if (next.isAfter(currentMonth)) {
      return;
    }
    state = next;
  }
}

/// Whether the selected month is before the current month from the clock.
final analyticsCanGoNextMonthProvider = Provider<bool>((ref) {
  final month = ref.watch(analyticsMonthProvider);
  final now = ref.watch(analyticsClockProvider)();
  final currentMonth = DateTime(now.year, now.month);
  return month.isBefore(currentMonth);
});

/// Pure aggregation for the selected month and active base currency.
final analyticsSummaryProvider = Provider<AnalyticsSummary>((ref) {
  final month = ref.watch(analyticsMonthProvider);
  final baseCurrency = ref.watch(baseCurrencyProvider);
  final expenses = ref.watch(expensesStreamProvider).value ?? const <Expense>[];
  final rates = ref.watch(exchangeRatesProvider).value;

  return AnalyticsCalculator.calculate(
    year: month.year,
    month: month.month,
    baseCurrency: baseCurrency,
    expenses: expenses,
    rates: rates,
  );
});
