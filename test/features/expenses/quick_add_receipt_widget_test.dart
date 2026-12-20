import 'dart:convert';
import 'dart:io';

import 'package:expense_tracker/core/network/connectivity_providers.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/bills/data/bill_remote_data_source.dart';
import 'package:expense_tracker/features/bills/data/in_memory_bill_repository.dart';
import 'package:expense_tracker/features/bills/presentation/bill_providers.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/currency/presentation/currency_providers.dart';
import 'package:expense_tracker/features/expenses/data/in_memory_expense_repository.dart';
import 'package:expense_tracker/features/expenses/data/receipt_storage_service.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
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

class _FakeReceiptStorage implements ReceiptStorage {
  ReceiptPickResult result = const ReceiptCancelled();
  ReceiptSource? lastSource;
  final List<String?> deletedPaths = <String?>[];

  @override
  Future<ReceiptPickResult> pickAndStore(ReceiptSource source) async {
    lastSource = source;
    return result;
  }

  @override
  Future<void> deleteStoredReceipt(String? path) async {
    deletedPaths.add(path);
  }
}

void main() {
  late Directory tempDir;
  late File receiptFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_ui_test_');
    receiptFile = File('${tempDir.path}${Platform.pathSeparator}receipt.png');
    // Valid 1x1 transparent PNG so the preview decodes cleanly in tests.
    await receiptFile.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      ),
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> settle(WidgetTester tester) {
    return tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );
  }

  Widget buildHome({
    required InMemoryExpenseRepository expenseRepo,
    required InMemoryBillRepository billRepo,
    required ReceiptStorage receiptStorage,
  }) {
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
        expenseRepositoryProvider.overrideWithValue(expenseRepo),
        billRepositoryProvider.overrideWithValue(billRepo),
        receiptStorageProvider.overrideWithValue(receiptStorage),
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
      ],
      child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
    );
  }

  testWidgets(
    'QuickAdd attaches a receipt, sets warranty, and shows tile indicators',
    (tester) async {
      final expenseRepo = InMemoryExpenseRepository();
      final billRepo = InMemoryBillRepository();
      final fakeStorage = _FakeReceiptStorage()
        ..result = ReceiptStored(receiptFile.path);
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      await tester.pumpWidget(
        buildHome(
          expenseRepo: expenseRepo,
          billRepo: billRepo,
          receiptStorage: fakeStorage,
        ),
      );
      await settle(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);

      await tester.enterText(find.byType(TextField).first, 'coffee 5 usd food');
      await settle(tester);

      final galleryButton = find.text('Gallery');
      await tester.ensureVisible(galleryButton);
      await settle(tester);
      await tester.tap(galleryButton);
      await settle(tester);

      expect(fakeStorage.lastSource, ReceiptSource.gallery);
      expect(find.text('Receipt attached'), findsOneWidget);

      final setDateButton = find.text('Set date');
      await tester.ensureVisible(setDateButton);
      await settle(tester);
      await tester.tap(setDateButton);
      await settle(tester);
      expect(find.text('OK'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(find.textContaining('Warranty until'), findsOneWidget);

      await tester.tap(find.text('Save Expense'));
      await settle(tester);

      final stored = expenseRepo.allRecords.single;
      expect(stored.title, 'Coffee');
      expect(stored.receiptLocalPath, receiptFile.path);
      expect(stored.warrantyExpiresAt, isNotNull);
      expect(fakeStorage.deletedPaths, isNot(contains(receiptFile.path)));

      expect(find.byTooltip('Receipt attached'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Tooltip &&
              (widget.message ?? '').startsWith('Warranty until'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'editing an expense removes receipt, resets remote path, and cleans up file',
    (tester) async {
      final expense = Expense(
        id: 'exp-1',
        title: 'Headphones',
        amountMinor: 9900,
        currency: CurrencyCode.USD,
        category: ExpenseCategory.shopping,
        expenseDate: DateTime.utc(2026, 12, 18),
        receiptLocalPath: '/old/receipts/headphones.jpg',
        receiptRemotePath: 'user-1/exp-1.jpg',
        updatedAt: DateTime.utc(2026, 12, 18),
        syncStatus: SyncStatus.synced,
      );
      final expenseRepo = InMemoryExpenseRepository(initialExpenses: [expense]);
      final billRepo = InMemoryBillRepository();
      final fakeStorage = _FakeReceiptStorage();
      addTearDown(expenseRepo.dispose);
      addTearDown(billRepo.dispose);

      await tester.pumpWidget(
        buildHome(
          expenseRepo: expenseRepo,
          billRepo: billRepo,
          receiptStorage: fakeStorage,
        ),
      );
      await settle(tester);

      expect(find.byTooltip('Receipt attached'), findsOneWidget);

      await tester.tap(find.text('Headphones'));
      await settle(tester);
      expect(find.text('Edit Expense'), findsOneWidget);

      final removeButton = find.text('Remove');
      await tester.ensureVisible(removeButton);
      await settle(tester);
      await tester.tap(removeButton);
      await settle(tester);

      await tester.tap(find.text('Save Changes'));
      await settle(tester);

      final stored = expenseRepo.allRecords.single;
      expect(stored.receiptLocalPath, isNull);
      expect(stored.receiptRemotePath, isNull);
      expect(stored.syncStatus, SyncStatus.pending);
      expect(
        fakeStorage.deletedPaths,
        contains('/old/receipts/headphones.jpg'),
      );
      expect(find.byTooltip('Receipt attached'), findsNothing);
    },
  );
}
