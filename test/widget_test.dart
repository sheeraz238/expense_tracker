import 'package:expense_tracker/core/network/connectivity_providers.dart';
import 'package:expense_tracker/core/theme/app_text_styles.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/bills/data/bill_remote_data_source.dart';
import 'package:expense_tracker/features/bills/data/in_memory_bill_repository.dart';
import 'package:expense_tracker/features/bills/presentation/bill_providers.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/currency/presentation/currency_providers.dart';
import 'package:expense_tracker/features/expenses/data/in_memory_expense_repository.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/presentation/expense_providers.dart';
import 'package:expense_tracker/features/expenses/presentation/sync_providers.dart';
import 'package:expense_tracker/features/settings/domain/auth_repository.dart';
import 'package:expense_tracker/features/settings/data/user_preferences_store.dart';
import 'package:expense_tracker/features/settings/presentation/auth_providers.dart';
import 'package:expense_tracker/features/settings/presentation/user_preferences_providers.dart';
import 'package:expense_tracker/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget buildTestApp() {
    final fakeRepo = InMemoryExpenseRepository();
    addTearDown(fakeRepo.dispose);
    final fakeBillRepo = InMemoryBillRepository();
    addTearDown(fakeBillRepo.dispose);

    final cachedRates = ExchangeRatesSnapshot(
      baseCurrency: CurrencyCode.USD,
      rates: const {
        CurrencyCode.USD: 1.0,
        CurrencyCode.EUR: 0.92,
        CurrencyCode.GBP: 0.79,
        CurrencyCode.PKR: 278.5,
      },
      lastFetchedAt: DateTime.utc(2026, 12, 19),
      isFromCache: true,
    );

    return ProviderScope(
      overrides: [
        expenseRepositoryProvider.overrideWithValue(fakeRepo),
        billRepositoryProvider.overrideWithValue(fakeBillRepo),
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
          (ref) => fakeRepo.watchExpenses().map(
            (_) => fakeRepo.allRecords
                .where((item) => item.syncStatus != SyncStatus.synced)
                .length,
          ),
        ),
        failedSyncCountProvider.overrideWith((ref) => Stream<int>.value(0)),
        billRemoteDataSourceProvider.overrideWithValue(
          const UnconfiguredBillRemoteDataSource(),
        ),
        exchangeRatesProvider.overrideWith((ref) async => cachedRates),
      ],
      child: const PocketLedgerApp(),
    );
  }

  testWidgets('AppShell renders 3 tabs and switches screens', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Default tab is Home with local-only sync badge and empty state.
    expect(find.text('Local only'), findsOneWidget);
    expect(find.text('Safe to spend today'), findsOneWidget);
    expect(find.text('No expenses yet'), findsOneWidget);

    // Switch to Analytics tab.
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('No spending this month'), findsOneWidget);

    // Switch to Settings tab.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Cloud Sync'), findsOneWidget);
    expect(find.text('Cloud sync is not configured'), findsOneWidget);

    // Switch back to Home tab.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('No expenses yet'), findsOneWidget);
  });

  testWidgets('QuickAddSheet validates input and supports add/edit/delete', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    // Open Quick Add sheet.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Quick Add'), findsOneWidget);

    // Saving empty form displays validation error.
    final saveButton = find.text('Save Expense');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount.'), findsOneWidget);

    // Enter smart text and verify live preview chips.
    await tester.enterText(
      find.byType(TextField).first,
      'uber 12.50 usd transport',
    );
    await tester.pumpAndSettle();
    expect(find.text(r'$12.50'), findsOneWidget);

    // Save expense and verify it appears on HomeScreen with pending badge.
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Uber'), findsOneWidget);
    expect(find.text(r'$12.50'), findsOneWidget);
    expect(find.text('Local only'), findsOneWidget);
    expect(find.text('No expenses yet'), findsNothing);

    // Tap expense to edit its title.
    await tester.tap(find.text('Uber'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Expense'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Uber'), 'Uber Ride');
    final saveChangesButton = find.text('Save Changes');
    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.tap(saveChangesButton);
    await tester.pumpAndSettle();
    expect(find.text('Uber Ride'), findsOneWidget);

    // Soft-delete via tile delete button hides it from active list while keeping row pending.
    await tester.tap(find.byTooltip('Delete expense'));
    await tester.pumpAndSettle();
    expect(find.text('No expenses yet'), findsOneWidget);
    expect(find.text('Local only'), findsOneWidget);
  });

  test('Themes use expected calm neutral base surfaces', () {
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.light.scaffoldBackgroundColor, const Color(0xFFF8FAFC));
    expect(AppTheme.light.colorScheme.surface, const Color(0xFFF8FAFC));

    expect(AppTheme.dark.brightness, Brightness.dark);
    expect(AppTheme.dark.scaffoldBackgroundColor, const Color(0xFF0F172A));
    expect(AppTheme.dark.colorScheme.surface, const Color(0xFF0F172A));
  });

  test('AppTextStyles.tabular enables tabularFigures once', () {
    final styled = AppTextStyles.tabular(const TextStyle(fontSize: 16));
    expect(styled.fontFeatures, contains(const FontFeature.tabularFigures()));

    final doubleStyled = AppTextStyles.tabular(styled);
    expect(
      doubleStyled.fontFeatures
          ?.where((feature) => feature == const FontFeature.tabularFigures())
          .length,
      1,
    );
  });
}
