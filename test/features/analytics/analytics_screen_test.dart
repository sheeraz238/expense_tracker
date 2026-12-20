import 'package:expense_tracker/core/errors/failure.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/analytics/presentation/analytics_providers.dart';
import 'package:expense_tracker/features/analytics/presentation/analytics_screen.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/currency/presentation/currency_providers.dart';
import 'package:expense_tracker/features/expenses/data/in_memory_expense_repository.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/presentation/expense_providers.dart';
import 'package:expense_tracker/features/settings/data/user_preferences_store.dart';
import 'package:expense_tracker/features/settings/presentation/user_preferences_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Expense _expense({
  required String id,
  required int amountMinor,
  required ExpenseCategory category,
  required DateTime date,
  CurrencyCode currency = CurrencyCode.USD,
  bool isDeleted = false,
}) {
  return Expense(
    id: id,
    title: 'Expense $id',
    amountMinor: amountMinor,
    currency: currency,
    category: category,
    expenseDate: date,
    updatedAt: date,
    isDeleted: isDeleted,
  );
}

final _rates = ExchangeRatesSnapshot(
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

Widget _buildAnalytics({
  required InMemoryExpenseRepository repo,
  required InMemoryUserPreferencesStore prefsStore,
  required DateTime now,
  ExchangeRatesSnapshot? rates,
  bool ratesFail = false,
  bool localRatesMissingPkr = false,
}) {
  return ProviderScope(
    overrides: [
      expenseRepositoryProvider.overrideWithValue(repo),
      userPreferencesStoreProvider.overrideWithValue(prefsStore),
      analyticsClockProvider.overrideWithValue(() => now),
      exchangeRatesProvider.overrideWith((ref) {
        if (localRatesMissingPkr) {
          final base = ref.watch(baseCurrencyProvider);
          final snapshot = base == CurrencyCode.EUR
              ? ExchangeRatesSnapshot(
                  baseCurrency: CurrencyCode.EUR,
                  rates: const {
                    CurrencyCode.EUR: 1.0,
                    CurrencyCode.USD: 1 / 0.92,
                  },
                  lastFetchedAt: DateTime.utc(2026, 12, 20),
                  isFromCache: true,
                )
              : ExchangeRatesSnapshot(
                  baseCurrency: CurrencyCode.USD,
                  rates: const {CurrencyCode.USD: 1.0, CurrencyCode.EUR: 0.92},
                  lastFetchedAt: DateTime.utc(2026, 12, 20),
                  isFromCache: true,
                );
          return Future<ExchangeRatesSnapshot>.value(snapshot);
        }
        if (ratesFail) {
          return Future<ExchangeRatesSnapshot>.error(
            const FailureException(NetworkFailure()),
          );
        }
        return Future<ExchangeRatesSnapshot>.value(rates ?? _rates);
      }),
    ],
    child: MaterialApp(theme: AppTheme.light, home: const AnalyticsScreen()),
  );
}

void main() {
  testWidgets(
    'shows month total, category breakdown, and disables next month at current month',
    (tester) async {
      final now = DateTime(2026, 12, 20);
      final repo = InMemoryExpenseRepository(
        initialExpenses: [
          _expense(
            id: 'dec-food',
            amountMinor: 1250,
            category: ExpenseCategory.food,
            date: DateTime(2026, 12, 5),
          ),
          _expense(
            id: 'dec-transport',
            amountMinor: 3750,
            category: ExpenseCategory.transport,
            date: DateTime(2026, 12, 6),
          ),
          _expense(
            id: 'dec-deleted',
            amountMinor: 9900,
            category: ExpenseCategory.bills,
            date: DateTime(2026, 12, 7),
            isDeleted: true,
          ),
          _expense(
            id: 'nov-shopping',
            amountMinor: 5000,
            category: ExpenseCategory.shopping,
            date: DateTime(2026, 11, 20),
          ),
        ],
      );
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildAnalytics(
          repo: repo,
          prefsStore: InMemoryUserPreferencesStore(),
          now: now,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text(r'$50.00'), findsOneWidget);
      expect(find.text('2 expenses this month'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('analytics-category-transport')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics-category-food')),
        findsOneWidget,
      );
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-donut')), findsOneWidget);

      final nextAtCurrent = tester.widget<IconButton>(
        find.byKey(const ValueKey('analytics-next-month')),
      );
      expect(nextAtCurrent.onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('analytics-prev-month')));
      await tester.pumpAndSettle();

      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text(r'$50.00'), findsNWidgets(2));
      expect(find.text('1 expense this month'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('analytics-category-shopping')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics-category-food')),
        findsNothing,
      );

      final nextInPast = tester.widget<IconButton>(
        find.byKey(const ValueKey('analytics-next-month')),
      );
      expect(nextInPast.onPressed, isNotNull);

      await tester.tap(find.byKey(const ValueKey('analytics-next-month')));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
    },
  );

  testWidgets('shows empty state when the selected month has no expenses', (
    tester,
  ) async {
    final repo = InMemoryExpenseRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      _buildAnalytics(
        repo: repo,
        prefsStore: InMemoryUserPreferencesStore(),
        now: DateTime(2026, 12, 20),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No spending this month'), findsOneWidget);
    expect(find.byKey(const ValueKey('analytics-donut')), findsNothing);
    final nextButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('analytics-next-month')),
    );
    expect(nextButton.onPressed, isNull);
  });

  testWidgets(
    'shows unconverted notice instead of empty state when all expenses lack FX rates',
    (tester) async {
      final repo = InMemoryExpenseRepository(
        initialExpenses: [
          _expense(
            id: 'pkr-only',
            amountMinor: 250000,
            category: ExpenseCategory.food,
            date: DateTime(2026, 12, 10),
            currency: CurrencyCode.PKR,
          ),
        ],
      );
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildAnalytics(
          repo: repo,
          prefsStore: InMemoryUserPreferencesStore(),
          now: DateTime(2026, 12, 20),
          ratesFail: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('analytics-unconverted-notice')),
        findsOneWidget,
      );
      expect(find.text('No spending this month'), findsNothing);
      expect(
        find.textContaining('could not be converted because exchange rates'),
        findsOneWidget,
      );
      expect(find.text(r'$0.00'), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-donut')), findsNothing);
    },
  );

  testWidgets(
    'shows partial notice alongside converted total and reacts to base currency changes',
    (tester) async {
      final repo = InMemoryExpenseRepository(
        initialExpenses: [
          _expense(
            id: 'usd-food',
            amountMinor: 1000,
            category: ExpenseCategory.food,
            date: DateTime(2026, 12, 10),
          ),
          _expense(
            id: 'pkr-food',
            amountMinor: 250000,
            category: ExpenseCategory.food,
            date: DateTime(2026, 12, 11),
            currency: CurrencyCode.PKR,
          ),
        ],
      );
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        _buildAnalytics(
          repo: repo,
          prefsStore: InMemoryUserPreferencesStore(),
          now: DateTime(2026, 12, 20),
          localRatesMissingPkr: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(r'$10.00'), findsWidgets);
      expect(find.text('2 expenses this month'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('analytics-unconverted-notice')),
        findsOneWidget,
      );
      expect(find.textContaining('excluded from totals'), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-donut')), findsOneWidget);

      // Switch base currency while PKR still lacks a rate; USD recalculates.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AnalyticsScreen)),
      );
      await container
          .read(userPreferencesProvider.notifier)
          .setBaseCurrency(CurrencyCode.EUR);
      await tester.pumpAndSettle();

      expect(find.text('Total spent • EUR'), findsOneWidget);
      // USD 10.00 converts at 1 / 0.92 USD per EUR -> €9.20; PKR still skipped.
      expect(find.text('€9.20'), findsWidgets);
      expect(
        find.byKey(const ValueKey('analytics-unconverted-notice')),
        findsOneWidget,
      );
    },
  );
}
