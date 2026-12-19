import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/expenses/domain/budget.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/domain/safe_to_spend_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Expense expense({
    required String id,
    required int amountMinor,
    CurrencyCode currency = CurrencyCode.USD,
    DateTime? date,
    bool isDeleted = false,
  }) {
    final ts = date ?? DateTime.utc(2026, 12, 19);
    return Expense(
      id: id,
      title: 'Item $id',
      amountMinor: amountMinor,
      currency: currency,
      category: ExpenseCategory.food,
      expenseDate: ts,
      updatedAt: ts,
      isDeleted: isDeleted,
    );
  }

  final usdRates = ExchangeRatesSnapshot(
    baseCurrency: CurrencyCode.USD,
    rates: const {
      CurrencyCode.USD: 1.0,
      CurrencyCode.EUR: 0.92,
      CurrencyCode.GBP: 0.79,
      CurrencyCode.PKR: 250.0,
    },
    lastFetchedAt: DateTime.utc(2026, 12, 19),
    isFromCache: false,
  );

  const budget = Budget(
    id: 'b-1',
    monthKey: '2026-12',
    limitMinor: 31000, // $310.00
    currency: CurrencyCode.USD,
  );

  group('SafeToSpendCalculator', () {
    test('splits remaining budget across remaining days mid-month', () {
      // Dec 19 -> days 19..31 inclusive = 13 days remaining.
      final summary = SafeToSpendCalculator.calculate(
        budget: budget,
        expenses: [expense(id: '1', amountMinor: 5000)],
        now: DateTime(2026, 12, 19),
      );

      expect(summary.spentThisMonthMinor, 5000);
      expect(summary.remainingMinor, 26000);
      expect(summary.remainingDaysInclusive, 13);
      expect(summary.dailySafeMinor, 2000);
      expect(summary.isOverBudget, isFalse);
      expect(summary.missingRateCount, 0);
    });

    test('handles last day of month with remainingDaysInclusive == 1', () {
      final summary = SafeToSpendCalculator.calculate(
        budget: budget,
        expenses: [expense(id: '1', amountMinor: 21000)],
        now: DateTime(2026, 12, 31),
      );

      expect(summary.remainingDaysInclusive, 1);
      expect(summary.remainingMinor, 10000);
      expect(summary.dailySafeMinor, 10000);
    });

    test('returns zero daily safe amount when budget limit is zero', () {
      const zeroBudget = Budget(
        id: 'b-zero',
        monthKey: '2026-12',
        limitMinor: 0,
        currency: CurrencyCode.USD,
      );

      final summary = SafeToSpendCalculator.calculate(
        budget: zeroBudget,
        expenses: [expense(id: '1', amountMinor: 500)],
        now: DateTime(2026, 12, 19),
      );

      expect(summary.dailySafeMinor, 0);
      expect(summary.isOverBudget, isFalse);
    });

    test('flags over-budget state and clamps dailySafeMinor to zero', () {
      final summary = SafeToSpendCalculator.calculate(
        budget: budget,
        expenses: [expense(id: '1', amountMinor: 40000)],
        now: DateTime(2026, 12, 19),
      );

      expect(summary.remainingMinor, -9000);
      expect(summary.isOverBudget, isTrue);
      expect(summary.dailySafeMinor, 0);
    });

    test('converts multi-currency expenses and flags missing rates', () {
      final summary = SafeToSpendCalculator.calculate(
        budget: budget,
        expenses: [
          expense(id: 'usd', amountMinor: 1000, currency: CurrencyCode.USD),
          // 2500.00 PKR at 250 PKR/USD = $10.00 (1000 cents)
          expense(id: 'pkr', amountMinor: 250000, currency: CurrencyCode.PKR),
          // 92.00 EUR at 0.92 EUR/USD = $100.00 (10000 cents)
          expense(id: 'eur', amountMinor: 9200, currency: CurrencyCode.EUR),
        ],
        now: DateTime(2026, 12, 19),
        rates: usdRates,
      );

      expect(summary.spentThisMonthMinor, 12000);
      expect(summary.remainingMinor, 19000);
      // 19000 ~/ 13 = 1461 (integer floor division)
      expect(summary.dailySafeMinor, 1461);
      expect(summary.missingRateCount, 0);

      // Without rates, foreign currency expenses are counted as skipped.
      final offlineSummary = SafeToSpendCalculator.calculate(
        budget: budget,
        expenses: [
          expense(id: 'usd', amountMinor: 1000, currency: CurrencyCode.USD),
          expense(id: 'pkr', amountMinor: 250000, currency: CurrencyCode.PKR),
        ],
        now: DateTime(2026, 12, 19),
        rates: null,
      );

      expect(offlineSummary.spentThisMonthMinor, 1000);
      expect(offlineSummary.missingRateCount, 1);
    });

    test('ignores soft-deleted and previous-month expenses', () {
      final summary = SafeToSpendCalculator.calculate(
        budget: budget,
        expenses: [
          expense(id: 'active', amountMinor: 5000),
          expense(id: 'deleted', amountMinor: 9000, isDeleted: true),
          expense(
            id: 'last-month',
            amountMinor: 15000,
            date: DateTime.utc(2026, 11, 30),
          ),
        ],
        now: DateTime(2026, 12, 19),
      );

      expect(summary.spentThisMonthMinor, 5000);
      expect(summary.remainingMinor, 26000);
    });
  });
}
