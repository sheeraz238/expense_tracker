import 'package:expense_tracker/core/network/connectivity_providers.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/bills/data/bill_remote_data_source.dart';
import 'package:expense_tracker/features/bills/data/in_memory_bill_repository.dart';
import 'package:expense_tracker/features/bills/domain/recurring_bill.dart';
import 'package:expense_tracker/features/bills/presentation/bill_form_sheet.dart';
import 'package:expense_tracker/features/bills/presentation/bill_providers.dart';
import 'package:expense_tracker/features/bills/presentation/bills_sheet.dart';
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

void main() {
  Widget buildHomeScreen({
    required InMemoryExpenseRepository expenseRepo,
    required InMemoryBillRepository billRepo,
  }) {
    final cachedRates = ExchangeRatesSnapshot(
      baseCurrency: CurrencyCode.USD,
      rates: const {
        CurrencyCode.USD: 1.0,
        CurrencyCode.EUR: 0.92,
        CurrencyCode.GBP: 0.79,
        CurrencyCode.PKR: 278.5,
      },
      lastFetchedAt: DateTime.utc(2026, 2, 10),
      isFromCache: true,
    );

    return ProviderScope(
      overrides: [
        expenseRepositoryProvider.overrideWithValue(expenseRepo),
        billRepositoryProvider.overrideWithValue(billRepo),
        userPreferencesStoreProvider.overrideWithValue(
          InMemoryUserPreferencesStore(),
        ),
        isSupabaseConfiguredProvider.overrideWithValue(false),
        authRepositoryProvider.overrideWithValue(
          const UnconfiguredAuthRepository(),
        ),
        connectivityOnlineProvider.overrideWith(
          (ref) => Stream<bool>.value(true),
        ),
        unsyncedSyncCountProvider.overrideWith(
          (ref) => expenseRepo.watchExpenses().map(
            (_) => expenseRepo.allRecords
                .where((item) => item.syncStatus != SyncStatus.synced)
                .length,
          ),
        ),
        failedSyncCountProvider.overrideWith((ref) => Stream<int>.value(0)),
        billRemoteDataSourceProvider.overrideWithValue(
          const UnconfiguredBillRemoteDataSource(),
        ),
        exchangeRatesProvider.overrideWith((ref) async => cachedRates),
        billClockProvider.overrideWithValue(() => DateTime(2026, 2, 10)),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
    );
  }

  testWidgets('empty Upcoming Bills strip adds a bill and shows countdown', (
    tester,
  ) async {
    final expenseRepo = InMemoryExpenseRepository();
    final billRepo = InMemoryBillRepository();
    addTearDown(expenseRepo.dispose);
    addTearDown(billRepo.dispose);

    await tester.pumpWidget(
      buildHomeScreen(expenseRepo: expenseRepo, billRepo: billRepo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Upcoming Bills'), findsOneWidget);
    expect(find.text('No bills yet'), findsOneWidget);
    final addBill = find.text('Add bill');
    expect(addBill, findsOneWidget);

    await tester.tap(addBill);
    await tester.pumpAndSettle();
    expect(find.text('New Recurring Bill'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Rent');
    await tester.enterText(find.byType(TextField).at(1), '1200');
    // Pick a deterministic due day instead of depending on DateTime.now().
    final dueDayDropdown = find.byType(DropdownButtonFormField<int>);
    await tester.ensureVisible(dueDayDropdown);
    await tester.pumpAndSettle();
    await tester.tap(dueDayDropdown);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Day 15').last,
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Day 15').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add Bill'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Bill'));
    await tester.pumpAndSettle();

    expect(billRepo.allRecords, hasLength(1));
    final stored = billRepo.allRecords.single;
    expect(stored.title, 'Rent');
    expect(stored.amountMinor, 120000);
    expect(stored.currency, CurrencyCode.USD);
    expect(stored.category, ExpenseCategory.bills);
    expect(stored.isActive, isTrue);

    expect(find.text('Rent'), findsOneWidget);
    expect(find.text(r'$1,200.00'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);
  });

  testWidgets(
    'Upcoming Bills shows countdown and manage sheet edits/toggles/deletes',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final expenseRepo = InMemoryExpenseRepository();
      final billRepo = InMemoryBillRepository(
        initialBills: [
          RecurringBill(
            id: 'bill-1',
            title: 'Internet',
            amountMinor: 5000,
            currency: CurrencyCode.USD,
            category: ExpenseCategory.bills,
            dueDayOfMonth: 15,
            updatedAt: DateTime.utc(2026, 2, 1),
          ),
        ],
      );
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      await tester.pumpWidget(
        buildHomeScreen(expenseRepo: expenseRepo, billRepo: billRepo),
      );
      await tester.pumpAndSettle();

      // Fixed clock is Feb 10, 2026, so day 15 is in 5 days.
      expect(find.text('In 5 days'), findsOneWidget);
      expect(find.text('Manage'), findsOneWidget);

      await tester.tap(find.text('Manage'));
      await tester.pumpAndSettle();
      expect(find.byType(BillsSheet), findsOneWidget);
      expect(find.text('Recurring Bills'), findsOneWidget);

      // Toggle paused in the manager sheet.
      await tester.tap(
        find.descendant(
          of: find.byType(BillsSheet),
          matching: find.byType(Switch),
        ),
      );
      await tester.pumpAndSettle();
      expect(billRepo.allRecords.single.isActive, isFalse);
      expect(
        find.descendant(
          of: find.byType(BillsSheet),
          matching: find.text('Paused • Day 15'),
        ),
        findsOneWidget,
      );

      // Tap row to edit title and reactivate.
      await tester.tap(
        find.descendant(
          of: find.byType(BillsSheet),
          matching: find.text('Internet'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BillFormSheet), findsOneWidget);
      expect(find.text('Edit Recurring Bill'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'Internet Fiber');
      final formSwitch = find.descendant(
        of: find.byType(BillFormSheet),
        matching: find.byType(Switch),
      );
      await tester.tap(formSwitch);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final updated = billRepo.allRecords.single;
      expect(updated.title, 'Internet Fiber');
      expect(updated.isActive, isTrue);
      expect(updated.syncStatus, SyncStatus.pending);
      expect(
        find.descendant(
          of: find.byType(BillsSheet),
          matching: find.text('Internet Fiber'),
        ),
        findsOneWidget,
      );

      // Tap row again and soft-delete from the form.
      await tester.tap(
        find.descendant(
          of: find.byType(BillsSheet),
          matching: find.text('Internet Fiber'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete bill'));
      await tester.pumpAndSettle();

      expect(billRepo.allRecords.single.isDeleted, isTrue);
      expect(
        find.descendant(
          of: find.byType(BillsSheet),
          matching: find.text('No recurring bills yet'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'paused-only bills show No active bills empty state with action',
    (tester) async {
      final expenseRepo = InMemoryExpenseRepository();
      final billRepo = InMemoryBillRepository(
        initialBills: [
          RecurringBill(
            id: 'paused-1',
            title: 'Gym',
            amountMinor: 3000,
            currency: CurrencyCode.USD,
            category: ExpenseCategory.health,
            dueDayOfMonth: 10,
            isActive: false,
            updatedAt: DateTime.utc(2026, 2, 1),
          ),
        ],
      );
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      await tester.pumpWidget(
        buildHomeScreen(expenseRepo: expenseRepo, billRepo: billRepo),
      );
      await tester.pumpAndSettle();

      expect(find.text('No active bills'), findsOneWidget);
      expect(find.text('Add bill'), findsOneWidget);
      expect(find.text('Manage'), findsOneWidget);
      expect(find.text('Gym'), findsNothing);
    },
  );
}
