import 'package:expense_tracker/features/analytics/domain/analytics_calculator.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Expense expense({
    required String id,
    required int amountMinor,
    required ExpenseCategory category,
    CurrencyCode currency = CurrencyCode.USD,
    DateTime? date,
    bool isDeleted = false,
  }) {
    final timestamp = date ?? DateTime.utc(2026, 12, 10);
    return Expense(
      id: id,
      title: 'Item $id',
      amountMinor: amountMinor,
      currency: currency,
      category: category,
      expenseDate: timestamp,
      updatedAt: timestamp,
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
    lastFetchedAt: DateTime.utc(2026, 12, 20),
    isFromCache: false,
  );

  group('AnalyticsCalculator', () {
    test(
      'aggregates single-currency totals and sorts categories descending',
      () {
        final summary = AnalyticsCalculator.calculate(
          year: 2026,
          month: 12,
          baseCurrency: CurrencyCode.USD,
          expenses: [
            expense(
              id: 'food-1',
              amountMinor: 2500,
              category: ExpenseCategory.food,
              date: DateTime.utc(2026, 12, 2),
            ),
            expense(
              id: 'transport-1',
              amountMinor: 3750,
              category: ExpenseCategory.transport,
              date: DateTime.utc(2026, 12, 12),
            ),
            expense(
              id: 'food-2',
              amountMinor: 1250,
              category: ExpenseCategory.food,
              date: DateTime.utc(2026, 12, 18),
            ),
          ],
        );

        expect(summary.totalSpentMinor, 7500);
        expect(summary.expenseCount, 3);
        expect(summary.skippedUnconvertedCount, 0);
        expect(summary.categories.map((item) => item.category), [
          ExpenseCategory.food,
          ExpenseCategory.transport,
        ]);
        expect(summary.categories[0].amountMinor, 3750);
        expect(summary.categories[0].percentage, 50);
        expect(summary.categories[1].amountMinor, 3750);
        expect(summary.categories[1].percentage, 50);
        expect(
          summary.categories.fold<int>(0, (sum, item) => sum + item.percentage),
          100,
        );
      },
    );

    test('allocates whole-number percentages that sum to exactly 100', () {
      final summary = AnalyticsCalculator.calculate(
        year: 2026,
        month: 12,
        baseCurrency: CurrencyCode.USD,
        expenses: [
          expense(id: 'a', amountMinor: 1000, category: ExpenseCategory.food),
          expense(
            id: 'b',
            amountMinor: 1000,
            category: ExpenseCategory.transport,
          ),
          expense(
            id: 'c',
            amountMinor: 1000,
            category: ExpenseCategory.shopping,
          ),
        ],
      );

      expect(summary.totalSpentMinor, 3000);
      expect(summary.categories.map((item) => item.percentage), [34, 33, 33]);
      expect(
        summary.categories.fold<int>(0, (sum, item) => sum + item.percentage),
        100,
      );
    });

    test('ignores soft-deleted expenses and other months', () {
      final summary = AnalyticsCalculator.calculate(
        year: 2026,
        month: 12,
        baseCurrency: CurrencyCode.USD,
        expenses: [
          expense(
            id: 'active',
            amountMinor: 5000,
            category: ExpenseCategory.food,
          ),
          expense(
            id: 'deleted',
            amountMinor: 9000,
            category: ExpenseCategory.bills,
            isDeleted: true,
          ),
          expense(
            id: 'november',
            amountMinor: 15000,
            category: ExpenseCategory.shopping,
            date: DateTime.utc(2026, 11, 30),
          ),
          expense(
            id: 'january',
            amountMinor: 7000,
            category: ExpenseCategory.health,
            date: DateTime.utc(2027, 1, 1),
          ),
        ],
      );

      expect(summary.expenseCount, 1);
      expect(summary.totalSpentMinor, 5000);
      expect(summary.skippedUnconvertedCount, 0);
      expect(summary.categories.single.category, ExpenseCategory.food);
      expect(summary.categories.single.percentage, 100);
    });

    test('converts mixed currencies into base currency with rates', () {
      final summary = AnalyticsCalculator.calculate(
        year: 2026,
        month: 12,
        baseCurrency: CurrencyCode.USD,
        rates: usdRates,
        expenses: [
          // $10.00
          expense(
            id: 'usd',
            amountMinor: 1000,
            currency: CurrencyCode.USD,
            category: ExpenseCategory.food,
          ),
          // 2500.00 PKR / 250 PKR per USD = $10.00
          expense(
            id: 'pkr',
            amountMinor: 250000,
            currency: CurrencyCode.PKR,
            category: ExpenseCategory.food,
          ),
          // 92.00 EUR / 0.92 EUR per USD = $100.00
          expense(
            id: 'eur',
            amountMinor: 9200,
            currency: CurrencyCode.EUR,
            category: ExpenseCategory.transport,
          ),
        ],
      );

      expect(summary.totalSpentMinor, 12000);
      expect(summary.expenseCount, 3);
      expect(summary.skippedUnconvertedCount, 0);
      expect(summary.categories.length, 2);
      expect(summary.categories[0].category, ExpenseCategory.transport);
      expect(summary.categories[0].amountMinor, 10000);
      expect(summary.categories[0].percentage, 83);
      expect(summary.categories[1].category, ExpenseCategory.food);
      expect(summary.categories[1].amountMinor, 2000);
      expect(summary.categories[1].percentage, 17);
      expect(
        summary.categories.fold<int>(0, (sum, item) => sum + item.percentage),
        100,
      );
    });

    test('never raw-sums mixed currencies when rates are missing', () {
      final summary = AnalyticsCalculator.calculate(
        year: 2026,
        month: 12,
        baseCurrency: CurrencyCode.USD,
        rates: null,
        expenses: [
          expense(
            id: 'usd',
            amountMinor: 1000,
            currency: CurrencyCode.USD,
            category: ExpenseCategory.food,
          ),
          expense(
            id: 'pkr',
            amountMinor: 250000,
            currency: CurrencyCode.PKR,
            category: ExpenseCategory.food,
          ),
        ],
      );

      // Only the USD expense is included; PKR is skipped instead of adding
      // 250000 raw minor units to 1000.
      expect(summary.totalSpentMinor, 1000);
      expect(summary.expenseCount, 2);
      expect(summary.skippedUnconvertedCount, 1);
      expect(summary.categories.single.amountMinor, 1000);
      expect(summary.categories.single.percentage, 100);
    });

    test('tracks a partially missing rate snapshot per currency', () {
      final missingPkrRates = ExchangeRatesSnapshot(
        baseCurrency: CurrencyCode.USD,
        rates: const {CurrencyCode.USD: 1.0, CurrencyCode.EUR: 0.92},
        lastFetchedAt: DateTime.utc(2026, 12, 20),
        isFromCache: true,
      );

      final summary = AnalyticsCalculator.calculate(
        year: 2026,
        month: 12,
        baseCurrency: CurrencyCode.USD,
        rates: missingPkrRates,
        expenses: [
          expense(
            id: 'eur',
            amountMinor: 9200,
            currency: CurrencyCode.EUR,
            category: ExpenseCategory.shopping,
          ),
          expense(
            id: 'pkr',
            amountMinor: 250000,
            currency: CurrencyCode.PKR,
            category: ExpenseCategory.bills,
          ),
        ],
      );

      expect(summary.totalSpentMinor, 10000);
      expect(summary.expenseCount, 2);
      expect(summary.skippedUnconvertedCount, 1);
      expect(summary.categories.single.category, ExpenseCategory.shopping);
    });

    test(
      'returns zero total and zero categories when all expenses are skipped',
      () {
        final summary = AnalyticsCalculator.calculate(
          year: 2026,
          month: 12,
          baseCurrency: CurrencyCode.USD,
          rates: null,
          expenses: [
            expense(
              id: 'pkr',
              amountMinor: 250000,
              currency: CurrencyCode.PKR,
              category: ExpenseCategory.food,
            ),
          ],
        );

        expect(summary.totalSpentMinor, 0);
        expect(summary.expenseCount, 1);
        expect(summary.skippedUnconvertedCount, 1);
        expect(summary.categories, isEmpty);
        expect(summary.hasExpenses, isTrue);
        expect(summary.hasConvertibleSpending, isFalse);
      },
    );
  });
}
