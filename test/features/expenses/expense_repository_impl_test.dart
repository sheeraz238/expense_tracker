import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/features/expenses/data/expense_repository_impl.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ExpenseRepositoryImpl repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = ExpenseRepositoryImpl(db.expenseDao);
  });

  tearDown(() async {
    await db.close();
  });

  Expense buildExpense({
    required String id,
    String title = 'Chai',
    int amountMinor = 25075,
    CurrencyCode currency = CurrencyCode.PKR,
    ExpenseCategory category = ExpenseCategory.food,
    DateTime? expenseDate,
    DateTime? warrantyExpiresAt,
    String? receiptLocalPath,
    String? receiptRemotePath,
  }) {
    final timestamp = DateTime.utc(2026, 12, 18, 10, 30, 45, 123);
    return Expense(
      id: id,
      title: title,
      amountMinor: amountMinor,
      currency: currency,
      category: category,
      expenseDate: expenseDate ?? timestamp,
      updatedAt: timestamp,
      warrantyExpiresAt: warrantyExpiresAt,
      receiptLocalPath: receiptLocalPath,
      receiptRemotePath: receiptRemotePath,
    );
  }

  test(
    'addExpense persists and emits exact int amountMinor and metadata',
    () async {
      final warrantyDate = DateTime.utc(2027, 12, 18, 0, 0, 0);
      final expense = buildExpense(
        id: 'exp-1',
        title: 'Mechanical Keyboard',
        amountMinor: 12999,
        currency: CurrencyCode.USD,
        category: ExpenseCategory.shopping,
        warrantyExpiresAt: warrantyDate,
        receiptLocalPath: '/receipts/exp-1.jpg',
      );

      final firstEmission = repository.watchExpenses().first;
      expect(await firstEmission, isEmpty);

      await repository.addExpense(expense);

      final stored = await repository.watchExpenses().first;
      expect(stored, hasLength(1));

      final row = stored.single;
      expect(row.id, 'exp-1');
      expect(row.title, 'Mechanical Keyboard');
      expect(row.amountMinor, 12999);
      expect(row.currency, CurrencyCode.USD);
      expect(row.category, ExpenseCategory.shopping);
      expect(row.expenseDate, expense.expenseDate.toUtc());
      expect(row.warrantyExpiresAt, warrantyDate);
      expect(row.receiptLocalPath, '/receipts/exp-1.jpg');
      expect(row.isDeleted, isFalse);
      expect(row.syncStatus, SyncStatus.pending);
    },
  );

  test('updateExpense persists changes and marks syncStatus pending', () async {
    final original = buildExpense(id: 'exp-2', title: 'Uber', amountMinor: 850);
    await repository.addExpense(original);

    // Simulate a previously synced row in SQLite.
    final syncedTime = DateTime.utc(2026, 12, 1, 0, 0, 0);
    await (db.update(
      db.expenses,
    )..where((tbl) => tbl.id.equals('exp-2'))).write(
      ExpensesCompanion(
        syncStatus: const Value('synced'),
        updatedAt: Value(syncedTime),
      ),
    );

    final beforeUpdate = await db.expenseDao.getById('exp-2');
    expect(beforeUpdate?.syncStatus, 'synced');

    await repository.updateExpense(
      original.copyWith(
        title: 'Uber Airport',
        amountMinor: 2450,
        currency: CurrencyCode.EUR,
        category: ExpenseCategory.transport,
      ),
    );

    final afterUpdate = (await repository.watchExpenses().first).single;
    expect(afterUpdate.title, 'Uber Airport');
    expect(afterUpdate.amountMinor, 2450);
    expect(afterUpdate.currency, CurrencyCode.EUR);
    expect(afterUpdate.category, ExpenseCategory.transport);
    expect(afterUpdate.syncStatus, SyncStatus.pending);
    expect(afterUpdate.updatedAt.isAfter(syncedTime), isTrue);
  });

  test('updateExpense throws StateError when id does not exist', () async {
    final missing = buildExpense(id: 'missing-id');
    await expectLater(repository.updateExpense(missing), throwsStateError);
  });

  test(
    'softDeleteExpense hides row from stream but keeps it in SQLite',
    () async {
      final expense = buildExpense(id: 'exp-3', title: 'Coffee');
      await repository.addExpense(expense);

      // Mark as synced first so we prove soft-delete sets syncStatus back to pending.
      await (db.update(db.expenses)..where((tbl) => tbl.id.equals('exp-3')))
          .write(const ExpensesCompanion(syncStatus: Value('synced')));
      expect(await db.expenseDao.watchPendingSyncCount().first, 0);

      await repository.softDeleteExpense('exp-3');

      final activeList = await repository.watchExpenses().first;
      expect(activeList, isEmpty);

      final rawRow = await db.expenseDao.getById('exp-3');
      expect(rawRow, isNotNull);
      expect(rawRow!.isDeleted, isTrue);
      expect(rawRow.syncStatus, 'pending');
      expect(await db.expenseDao.watchPendingSyncCount().first, 1);
    },
  );

  test(
    'updateExpense persists explicit SQL NULL for removed receipt paths',
    () async {
      final original = buildExpense(
        id: 'exp-receipt',
        title: 'Headphones',
        receiptLocalPath: '/receipts/old.jpg',
        receiptRemotePath: 'user-1/exp-receipt.jpg',
      );
      await repository.addExpense(original);

      final before = await db.expenseDao.getById('exp-receipt');
      expect(before!.receiptLocalPath, '/receipts/old.jpg');
      expect(before.receiptRemotePath, 'user-1/exp-receipt.jpg');

      await repository.updateExpense(
        original.copyWith(receiptLocalPath: null, receiptRemotePath: null),
      );

      final rawRow = await db.expenseDao.getById('exp-receipt');
      expect(rawRow, isNotNull);
      expect(rawRow!.receiptLocalPath, isNull);
      expect(rawRow.receiptRemotePath, isNull);

      final streamed = (await repository.watchExpenses().first).single;
      expect(streamed.receiptLocalPath, isNull);
      expect(streamed.receiptRemotePath, isNull);
    },
  );

  test('watchActiveExpenses sorts newest expenseDate first', () async {
    final older = buildExpense(
      id: 'old',
      title: 'Older',
      expenseDate: DateTime.utc(2026, 12, 10),
    );
    final newer = buildExpense(
      id: 'new',
      title: 'Newer',
      expenseDate: DateTime.utc(2026, 12, 19),
    );

    await repository.addExpense(older);
    await repository.addExpense(newer);

    final active = await repository.watchExpenses().first;
    expect(active.map((e) => e.id).toList(), ['new', 'old']);
  });

  test(
    'ExchangeRateDao upserts, reads back, and replaces cached rates',
    () async {
      expect(await db.exchangeRateDao.getExchangeRates('USD'), isNull);

      final initialTime = DateTime.utc(2026, 12, 19, 8, 0, 0, 500);
      final initialRates = jsonEncode({'EUR': 0.92, 'GBP': 0.79, 'PKR': 278.5});
      await db.exchangeRateDao.upsertExchangeRates(
        ExchangeRatesCompanion.insert(
          baseCurrency: 'USD',
          ratesJson: initialRates,
          lastFetchedAt: initialTime,
        ),
      );

      final stored = await db.exchangeRateDao.getExchangeRates('USD');
      expect(stored, isNotNull);
      expect(stored!.baseCurrency, 'USD');
      expect(stored.ratesJson, initialRates);
      expect(stored.lastFetchedAt, initialTime);

      final updatedTime = DateTime.utc(2026, 12, 19, 12, 0, 0, 250);
      final updatedRates = jsonEncode({'EUR': 0.93, 'GBP': 0.80, 'PKR': 279.0});
      await db.exchangeRateDao.upsertExchangeRates(
        ExchangeRatesCompanion.insert(
          baseCurrency: 'USD',
          ratesJson: updatedRates,
          lastFetchedAt: updatedTime,
        ),
      );

      final replaced = await db.exchangeRateDao.getExchangeRates('USD');
      expect(replaced!.ratesJson, updatedRates);
      expect(replaced.lastFetchedAt, updatedTime);
    },
  );
}
