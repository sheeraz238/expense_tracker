import 'package:expense_tracker/core/errors/failure.dart';
import 'package:expense_tracker/core/network/connectivity_providers.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/bills/data/bill_remote_data_source.dart';
import 'package:expense_tracker/features/bills/data/in_memory_bill_repository.dart';
import 'package:expense_tracker/features/bills/presentation/bill_providers.dart';
import 'package:expense_tracker/features/currency/domain/currency_repository.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/currency/presentation/currency_providers.dart';
import 'package:expense_tracker/features/expenses/data/in_memory_expense_repository.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/presentation/expense_providers.dart';
import 'package:expense_tracker/features/expenses/presentation/home_screen.dart';
import 'package:expense_tracker/features/expenses/presentation/sync_providers.dart';
import 'package:expense_tracker/features/settings/data/user_preferences_store.dart';
import 'package:expense_tracker/features/settings/domain/auth_repository.dart';
import 'package:expense_tracker/features/settings/presentation/auth_providers.dart';
import 'package:expense_tracker/features/settings/presentation/user_preferences_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ExchangeRatesSnapshot _cachedRates() {
  return ExchangeRatesSnapshot(
    baseCurrency: CurrencyCode.USD,
    rates: const {
      CurrencyCode.USD: 1.0,
      CurrencyCode.EUR: 0.92,
      CurrencyCode.GBP: 0.79,
      CurrencyCode.PKR: 250.0,
    },
    lastFetchedAt: DateTime.utc(2026, 12, 19),
    isFromCache: true,
  );
}

class _SequenceCurrencyRepository implements CurrencyRepository {
  _SequenceCurrencyRepository(this._responses);

  final List<Object> _responses;
  int calls = 0;

  @override
  Future<ExchangeRatesSnapshot> getRates({
    required CurrencyCode baseCurrency,
    bool forceRefresh = false,
  }) async {
    final index = calls < _responses.length ? calls : _responses.length - 1;
    calls++;
    final response = _responses[index];
    if (response is ExchangeRatesSnapshot) {
      return response;
    }
    throw response;
  }
}

Widget _buildHome({
  required InMemoryExpenseRepository expenseRepo,
  required InMemoryBillRepository billRepo,
  required InMemoryUserPreferencesStore prefsStore,
  bool isCurrencyApiConfigured = true,
  ExchangeRatesSnapshot? rates,
  bool ratesFail = false,
  CurrencyRepository? currencyRepository,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      expenseRepositoryProvider.overrideWithValue(expenseRepo),
      billRepositoryProvider.overrideWithValue(billRepo),
      userPreferencesStoreProvider.overrideWithValue(prefsStore),
      isSupabaseConfiguredProvider.overrideWithValue(false),
      authRepositoryProvider.overrideWithValue(
        const UnconfiguredAuthRepository(),
      ),
      connectivityOnlineProvider.overrideWith(
        (ref) => Stream<bool>.value(true),
      ),
      unsyncedSyncCountProvider.overrideWith((ref) => Stream<int>.value(0)),
      failedSyncCountProvider.overrideWith((ref) => Stream<int>.value(0)),
      billRemoteDataSourceProvider.overrideWithValue(
        const UnconfiguredBillRemoteDataSource(),
      ),
      currencyApiConfiguredProvider.overrideWithValue(isCurrencyApiConfigured),
      if (currencyRepository != null)
        currencyRepositoryProvider.overrideWithValue(currencyRepository)
      else
        exchangeRatesProvider.overrideWith((ref) {
          if (ratesFail) {
            return Future<ExchangeRatesSnapshot>.error(
              const FailureException(NetworkFailure()),
            );
          }
          return Future<ExchangeRatesSnapshot>.value(rates ?? _cachedRates());
        }),
    ],
    child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
  );
}

void main() {
  testWidgets(
    'unconfigured FX API shows Base currency only and header does not overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final expenseRepo = InMemoryExpenseRepository();
      final billRepo = InMemoryBillRepository();
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      await tester.pumpWidget(
        _buildHome(
          expenseRepo: expenseRepo,
          billRepo: billRepo,
          prefsStore: InMemoryUserPreferencesStore(),
          isCurrencyApiConfigured: false,
          rates: _cachedRates(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Safe to spend today'), findsOneWidget);
      expect(find.text('Base currency only'), findsOneWidget);
      expect(find.text('Cached rates'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('configured FX API shows cached and offline-only statuses', (
    tester,
  ) async {
    final expenseRepo = InMemoryExpenseRepository();
    final billRepo = InMemoryBillRepository();
    addTearDown(expenseRepo.dispose);
    addTearDown(billRepo.dispose);

    await tester.pumpWidget(
      _buildHome(
        expenseRepo: expenseRepo,
        billRepo: billRepo,
        prefsStore: InMemoryUserPreferencesStore(),
        rates: _cachedRates(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cached rates'), findsOneWidget);

    // Rebuild with a fetch failure and no cached snapshot available.
    await tester.pumpWidget(
      _buildHome(
        expenseRepo: expenseRepo,
        billRepo: billRepo,
        prefsStore: InMemoryUserPreferencesStore(),
        ratesFail: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rates offline • base currency only'), findsOneWidget);
  });

  testWidgets(
    'configured FX error with retained cached snapshot shows cached offline status',
    (tester) async {
      final expenseRepo = InMemoryExpenseRepository();
      final billRepo = InMemoryBillRepository();
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      final repository = _SequenceCurrencyRepository([
        _cachedRates(),
        const FailureException(NetworkFailure()),
      ]);

      await tester.pumpWidget(
        _buildHome(
          expenseRepo: expenseRepo,
          billRepo: billRepo,
          prefsStore: InMemoryUserPreferencesStore(),
          currencyRepository: repository,
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.calls, 1);
      expect(find.text('Cached rates'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      await container
          .read(userPreferencesProvider.notifier)
          .setBaseCurrency(CurrencyCode.EUR);
      await tester.pumpAndSettle();

      expect(repository.calls, greaterThanOrEqualTo(2));
      expect(find.text('Rates offline • cached'), findsOneWidget);
    },
  );

  testWidgets(
    'currency preference changes update Safe to Spend and Quick Add default',
    (tester) async {
      final expenseRepo = InMemoryExpenseRepository();
      final billRepo = InMemoryBillRepository();
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      await tester.pumpWidget(
        _buildHome(
          expenseRepo: expenseRepo,
          billRepo: billRepo,
          prefsStore: InMemoryUserPreferencesStore(),
          rates: _cachedRates(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining(r'$1,500.00 left'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      await container
          .read(userPreferencesProvider.notifier)
          .setBaseCurrency(CurrencyCode.EUR);
      await tester.pumpAndSettle();

      expect(find.textContaining('€1,500.00 left'), findsOneWidget);
      expect(container.read(monthlyBudgetProvider).currency, CurrencyCode.EUR);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      final eurChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'EUR'),
      );
      expect(eurChip.selected, isTrue);
    },
  );
}
