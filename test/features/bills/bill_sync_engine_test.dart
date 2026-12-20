import 'dart:async';

import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/features/bills/data/bill_mapper.dart';
import 'package:expense_tracker/features/bills/data/bill_remote_data_source.dart';
import 'package:expense_tracker/features/bills/domain/recurring_bill.dart';
import 'package:expense_tracker/features/expenses/data/expense_mapper.dart';
import 'package:expense_tracker/features/expenses/data/expense_remote_data_source.dart';
import 'package:expense_tracker/features/expenses/data/sync_cursor_store.dart';
import 'package:expense_tracker/features/expenses/data/sync_engine.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockBillRemoteDataSource extends Mock implements BillRemoteDataSource {}

class MockExpenseRemoteDataSource extends Mock
    implements ExpenseRemoteDataSource {}

RecurringBill _buildBill({
  String id = 'bill-1',
  String title = 'Internet',
  int amountMinor = 5000,
  CurrencyCode currency = CurrencyCode.USD,
  ExpenseCategory category = ExpenseCategory.bills,
  int dueDayOfMonth = 15,
  bool isActive = true,
  bool isDeleted = false,
  DateTime? updatedAt,
  SyncStatus syncStatus = SyncStatus.pending,
  int retryCount = 0,
}) {
  return RecurringBill(
    id: id,
    title: title,
    amountMinor: amountMinor,
    currency: currency,
    category: category,
    dueDayOfMonth: dueDayOfMonth,
    isActive: isActive,
    isDeleted: isDeleted,
    updatedAt: updatedAt ?? DateTime.utc(2026, 12, 19, 10),
    syncStatus: syncStatus,
    retryCount: retryCount,
  );
}

Expense _buildExpense({
  String id = 'exp-1',
  String title = 'Coffee',
  int amountMinor = 1250,
  DateTime? updatedAt,
  SyncStatus syncStatus = SyncStatus.pending,
  int retryCount = 0,
}) {
  return Expense(
    id: id,
    title: title,
    amountMinor: amountMinor,
    currency: CurrencyCode.USD,
    category: ExpenseCategory.food,
    expenseDate: DateTime.utc(2026, 12, 18, 10),
    updatedAt: updatedAt ?? DateTime.utc(2026, 12, 19, 10),
    syncStatus: syncStatus,
    retryCount: retryCount,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_buildBill());
    registerFallbackValue(_buildExpense());
  });

  late AppDatabase db;
  late MockBillRemoteDataSource billRemote;
  late MockExpenseRemoteDataSource expenseRemote;
  late InMemorySyncCursorStore cursorStore;
  late bool configured;
  late String? userId;
  late bool online;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    billRemote = MockBillRemoteDataSource();
    expenseRemote = MockExpenseRemoteDataSource();
    cursorStore = InMemorySyncCursorStore();
    configured = true;
    userId = 'user-1';
    online = true;

    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => const <RecurringBill>[]);
    when(() => billRemote.fetchRemoteBill(any())).thenAnswer((_) async => null);
    when(() => billRemote.upsertBill(any(), any())).thenAnswer((_) async {});
    when(() => expenseRemote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => const <Expense>[]);
    when(() => expenseRemote.fetchRemoteExpense(any()))
        .thenAnswer((_) async => null);
    when(() => expenseRemote.upsertExpense(any(), any()))
        .thenAnswer((_) async {});
  });

  tearDown(() async {
    await db.close();
  });

  SyncEngine engine() {
    return SyncEngine(
      expenseDao: db.expenseDao,
      remoteDataSource: expenseRemote,
      billDao: db.billDao,
      billRemoteDataSource: billRemote,
      cursorStore: cursorStore,
      isConfigured: () => configured,
      currentUserId: () => userId,
      isOnline: () async => online,
      receiptFileExists: (_) => true,
    );
  }

  Future<void> seedBill(RecurringBill bill) {
    return db.billDao.upsertBill(
      BillMapper.toCompanion(
        bill,
        updatedAtUtc: bill.updatedAt.toUtc(),
        syncStatus: bill.syncStatus,
      ),
    );
  }

  Future<void> seedExpense(Expense expense) {
    return db.expenseDao.upsertExpense(
      ExpenseMapper.toCompanion(
        expense,
        updatedAtUtc: expense.updatedAt.toUtc(),
        syncStatus: expense.syncStatus,
      ),
    );
  }

  test(
    'pushes pending bills and pulls remote bills including soft-deleted rows',
    () async {
      final pending = _buildBill(
        id: 'bill-1',
        title: 'Internet',
        updatedAt: DateTime.utc(2026, 12, 19, 10),
      );
      await seedBill(pending);

      RecurringBill? pushed;
      when(() => billRemote.upsertBill(any(), 'user-1'))
          .thenAnswer((invocation) async {
            pushed = invocation.positionalArguments[0] as RecurringBill;
          });

      final remoteDeleted = _buildBill(
        id: 'bill-deleted',
        title: 'Old Subscription',
        isDeleted: true,
        updatedAt: DateTime.utc(2026, 12, 19, 11),
        syncStatus: SyncStatus.synced,
      );
      final remoteNew = _buildBill(
        id: 'bill-2',
        title: 'Rent',
        amountMinor: 120000,
        dueDayOfMonth: 5,
        updatedAt: DateTime.utc(2026, 12, 19, 12),
        syncStatus: SyncStatus.synced,
      );
      when(() => billRemote.fetchUpdatedSince(any()))
          .thenAnswer((_) async => [remoteDeleted, remoteNew]);

      final result = await engine().sync(manual: true);

      expect(result.didRun, isTrue);
      expect(result.billsPushedCount, 1);
      expect(result.billsPulledCount, 2);
      expect(result.billsFailedCount, 0);
      expect(result.hasIssue, isFalse);
      expect(pushed, isNotNull);
      expect(pushed!.title, 'Internet');

      final pushedRow = await db.billDao.getById('bill-1');
      expect(pushedRow!.syncStatus, 'synced');
      expect(pushedRow.retryCount, 0);
      expect(pushedRow.updatedAt, pending.updatedAt);

      final pulledRow = await db.billDao.getById('bill-2');
      expect(pulledRow, isNotNull);
      expect(pulledRow!.title, 'Rent');
      expect(pulledRow.amountMinor, 120000);
      expect(pulledRow.dueDayOfMonth, 5);
      expect(pulledRow.syncStatus, 'synced');
      expect(pulledRow.retryCount, 0);

      final deletedRow = await db.billDao.getById('bill-deleted');
      expect(deletedRow, isNotNull);
      expect(deletedRow!.isDeleted, isTrue);
      expect(deletedRow.syncStatus, 'synced');

      final visible = await db.billDao.watchBills().first;
      expect(visible.map((row) => row.id), ['bill-2', 'bill-1']);

      expect(result.lastBillsPulledAtUtc, DateTime.utc(2026, 12, 19, 12));
      expect(cursorStore.lastBillsPulledAtUtc, DateTime.utc(2026, 12, 19, 12));
      expect(cursorStore.lastPulledAtUtc, isNull);
    },
  );

  test('merges newer remote bill during push instead of overwriting', () async {
    final local = _buildBill(
      id: 'bill-conflict',
      title: 'Local Title',
      updatedAt: DateTime.utc(2026, 12, 19, 10),
    );
    final remote = _buildBill(
      id: 'bill-conflict',
      title: 'Remote Title',
      amountMinor: 7500,
      isActive: false,
      updatedAt: DateTime.utc(2026, 12, 19, 11),
      syncStatus: SyncStatus.synced,
    );
    await seedBill(local);
    when(() => billRemote.fetchRemoteBill('bill-conflict'))
        .thenAnswer((_) async => remote);

    final result = await engine().sync(manual: true);

    expect(result.billsPushedCount, 0);
    expect(result.billsFailedCount, 0);
    verifyNever(() => billRemote.upsertBill(any(), any()));

    final row = await db.billDao.getById('bill-conflict');
    expect(row, isNotNull);
    expect(row!.title, 'Remote Title');
    expect(row.amountMinor, 7500);
    expect(row.isActive, isFalse);
    expect(row.syncStatus, 'synced');
    expect(row.retryCount, 0);
    expect(row.updatedAt, remote.updatedAt);
  });

  test('delta pull applies remote bills but never clobbers newer local pending bill', () async {
    final localEdit = _buildBill(
      id: 'bill-local',
      title: 'Local Edit',
      updatedAt: DateTime.utc(2026, 12, 19, 12),
      retryCount: 5,
    );
    await seedBill(localEdit);

    final olderRemoteSoftDelete = _buildBill(
      id: 'bill-local',
      title: 'Old Remote',
      isDeleted: true,
      updatedAt: DateTime.utc(2026, 12, 19, 11),
      syncStatus: SyncStatus.synced,
    );
    final remoteNew = _buildBill(
      id: 'bill-remote',
      title: 'Remote New',
      updatedAt: DateTime.utc(2026, 12, 19, 13),
      syncStatus: SyncStatus.synced,
    );
    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => [olderRemoteSoftDelete, remoteNew]);

    final result = await engine().sync(manual: false);

    expect(result.billsFailedCount, 0);
    expect(result.billsPulledCount, 1);

    final preserved = await db.billDao.getById('bill-local');
    expect(preserved, isNotNull);
    expect(preserved!.title, 'Local Edit');
    expect(preserved.isDeleted, isFalse);
    expect(preserved.syncStatus, 'pending');
    expect(preserved.retryCount, 5);
    expect(preserved.updatedAt, localEdit.updatedAt);

    final applied = await db.billDao.getById('bill-remote');
    expect(applied, isNotNull);
    expect(applied!.title, 'Remote New');
    expect(applied.syncStatus, 'synced');
    expect(applied.retryCount, 0);
  });

  test('concurrent local edit during bill push stays pending', () async {
    final original = _buildBill(
      id: 'bill-concurrent',
      title: 'Original',
      updatedAt: DateTime.utc(2026, 12, 19, 10),
    );
    await seedBill(original);

    when(() => billRemote.upsertBill(any(), 'user-1'))
        .thenAnswer((invocation) async {
          final edited = original.copyWith(
            title: 'Edited During Push',
            updatedAt: DateTime.utc(2026, 12, 19, 10, 5),
            syncStatus: SyncStatus.pending,
          );
          await seedBill(edited);
        });

    final result = await engine().sync(manual: true);

    expect(result.billsPushedCount, 0);
    expect(result.billsFailedCount, 0);
    verify(() => billRemote.upsertBill(any(), 'user-1')).called(1);

    final row = await db.billDao.getById('bill-concurrent');
    expect(row, isNotNull);
    expect(row!.title, 'Edited During Push');
    expect(row.syncStatus, 'pending');
    expect(row.updatedAt, DateTime.utc(2026, 12, 19, 10, 5));
  });

  test('bill and expense cursors are independent and preserve existing expense cursor', () async {
    await cursorStore.saveLastPulledAtUtc(
      userId: 'user-1',
      lastPulledAtUtc: DateTime.utc(2025, 1, 1),
    );

    final expenseSinceCalls = <DateTime?>[];
    final billSinceCalls = <DateTime?>[];
    var expenseCallCount = 0;
    var billCallCount = 0;

    when(() => expenseRemote.fetchUpdatedSince(any()))
        .thenAnswer((invocation) async {
          expenseSinceCalls.add(invocation.positionalArguments[0] as DateTime?);
          expenseCallCount++;
          if (expenseCallCount == 1) {
            return [
              _buildExpense(
                id: 'exp-remote',
                updatedAt: DateTime.utc(2025, 1, 2),
                syncStatus: SyncStatus.synced,
              ),
            ];
          }
          return const <Expense>[];
        });
    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((invocation) async {
          billSinceCalls.add(invocation.positionalArguments[0] as DateTime?);
          billCallCount++;
          if (billCallCount == 1) {
            return [
              _buildBill(
                id: 'bill-remote',
                updatedAt: DateTime.utc(2025, 1, 3),
                syncStatus: SyncStatus.synced,
              ),
            ];
          }
          return const <RecurringBill>[];
        });

    final syncEngine = engine();
    var result = await syncEngine.sync();

    expect(expenseSinceCalls, [DateTime.utc(2024, 12, 31, 23, 59, 59)]);
    expect(billSinceCalls, [null]);
    expect(result.lastPulledAtUtc, DateTime.utc(2025, 1, 2));
    expect(result.lastBillsPulledAtUtc, DateTime.utc(2025, 1, 3));
    expect(cursorStore.lastPulledAtUtc, DateTime.utc(2025, 1, 2));
    expect(cursorStore.lastBillsPulledAtUtc, DateTime.utc(2025, 1, 3));

    result = await syncEngine.sync();

    expect(expenseSinceCalls, [
      DateTime.utc(2024, 12, 31, 23, 59, 59),
      DateTime.utc(2025, 1, 1, 23, 59, 59),
    ]);
    expect(billSinceCalls, [null, DateTime.utc(2025, 1, 2, 23, 59, 59)]);
    expect(result.lastPulledAtUtc, DateTime.utc(2025, 1, 2));
    expect(result.lastBillsPulledAtUtc, DateTime.utc(2025, 1, 3));
    expect(cursorStore.lastPulledAtUtc, DateTime.utc(2025, 1, 2));
    expect(cursorStore.lastBillsPulledAtUtc, DateTime.utc(2025, 1, 3));
  });

  test('bill cursor advances to max returned updated_at and stays unchanged on zero rows', () async {
    await cursorStore.saveBillsCursor(
      userId: 'user-1',
      lastBillsPulledAtUtc: DateTime.utc(2025, 1, 1),
    );
    final sinceCalls = <DateTime?>[];
    var callCount = 0;
    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((invocation) async {
          sinceCalls.add(invocation.positionalArguments[0] as DateTime?);
          callCount++;
          if (callCount == 1) {
            return [
              _buildBill(
                id: 'bill-a',
                updatedAt: DateTime.utc(2025, 1, 2, 8),
                syncStatus: SyncStatus.synced,
              ),
              _buildBill(
                id: 'bill-b',
                updatedAt: DateTime.utc(2025, 1, 2, 12),
                syncStatus: SyncStatus.synced,
              ),
              _buildBill(
                id: 'bill-c',
                updatedAt: DateTime.utc(2025, 1, 2, 10),
                syncStatus: SyncStatus.synced,
              ),
            ];
          }
          return const <RecurringBill>[];
        });

    final syncEngine = engine();
    var result = await syncEngine.sync();

    final expectedMax = DateTime.utc(2025, 1, 2, 12);
    expect(result.lastBillsPulledAtUtc, expectedMax);
    expect(cursorStore.lastBillsPulledAtUtc, expectedMax);
    expect(result.pulledCount, 0);
    expect(cursorStore.lastPulledAtUtc, isNull);

    result = await syncEngine.sync();

    expect(result.lastBillsPulledAtUtc, expectedMax);
    expect(cursorStore.lastBillsPulledAtUtc, expectedMax);
    expect(sinceCalls, [
      DateTime.utc(2024, 12, 31, 23, 59, 59),
      DateTime.utc(2025, 1, 2, 11, 59, 59),
    ]);
  });

  test('per-bill failure increments retryCount without blocking later bills or expenses', () async {
    await seedBill(
      _buildBill(id: 'bill-bad', updatedAt: DateTime.utc(2026, 12, 19, 9)),
    );
    await seedBill(
      _buildBill(id: 'bill-good', updatedAt: DateTime.utc(2026, 12, 19, 10)),
    );
    await seedExpense(
      _buildExpense(id: 'exp-good', updatedAt: DateTime.utc(2026, 12, 19, 10)),
    );

    when(() => billRemote.upsertBill(any(), 'user-1'))
        .thenAnswer((invocation) async {
          final bill = invocation.positionalArguments[0] as RecurringBill;
          if (bill.id == 'bill-bad') {
            throw Exception('bills network down');
          }
        });

    final result = await engine().sync(manual: true);

    expect(result.billsFailedCount, 1);
    expect(result.billsPushedCount, 1);
    expect(result.failedCount, 0);
    expect(result.pushedCount, 1);
    expect(result.hasIssue, isTrue);
    expect(result.errorMessage, 'Something went wrong. Please try again.');

    final badRow = await db.billDao.getById('bill-bad');
    expect(badRow!.syncStatus, 'failed');
    expect(badRow.retryCount, 1);

    final goodRow = await db.billDao.getById('bill-good');
    expect(goodRow!.syncStatus, 'synced');
    expect(goodRow.retryCount, 0);

    final expenseRow = await db.expenseDao.getById('exp-good');
    expect(expenseRow!.syncStatus, 'synced');
  });

  test(
    'automatic sync skips bill retryCount >= 5 but manual sync retries',
    () async {
      await seedBill(_buildBill(id: 'bill-retry', retryCount: 5));

      final syncEngine = engine();
      var result = await syncEngine.sync();
      expect(result.didRun, isTrue);
      expect(result.billsPushedCount, 0);
      verifyNever(() => billRemote.upsertBill(any(), any()));

      result = await syncEngine.sync(manual: true);
      expect(result.billsPushedCount, 1);
      verify(() => billRemote.upsertBill(any(), any())).called(1);

      final row = await db.billDao.getById('bill-retry');
      expect(row!.syncStatus, 'synced');
      expect(row.retryCount, 0);
    },
  );

  test('bills pull error does not block expense push and pull', () async {
    await seedExpense(
      _buildExpense(id: 'exp-ok', updatedAt: DateTime.utc(2026, 12, 19, 10)),
    );
    final remoteExpense = _buildExpense(
      id: 'exp-pulled',
      updatedAt: DateTime.utc(2026, 12, 19, 11),
      syncStatus: SyncStatus.synced,
    );
    when(() => expenseRemote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => [remoteExpense]);
    when(() => billRemote.fetchUpdatedSince(any())).thenAnswer((_) async {
      throw Exception('bills backend down');
    });

    final result = await engine().sync(manual: true);

    expect(result.pushedCount, 1);
    expect(result.pulledCount, 1);
    expect(result.failedCount, 0);
    expect(result.errorMessage, 'Something went wrong. Please try again.');
    expect(result.hasIssue, isTrue);

    expect((await db.expenseDao.getById('exp-ok'))!.syncStatus, 'synced');
    final pulled = await db.expenseDao.getById('exp-pulled');
    expect(pulled, isNotNull);
    expect(pulled!.syncStatus, 'synced');
  });

  test('expense error does not block bill push and pull', () async {
    await seedExpense(
      _buildExpense(id: 'exp-fail', updatedAt: DateTime.utc(2026, 12, 19, 10)),
    );
    await seedBill(
      _buildBill(id: 'bill-ok', updatedAt: DateTime.utc(2026, 12, 19, 10)),
    );
    when(() => expenseRemote.fetchRemoteExpense(any())).thenAnswer((_) async {
      throw Exception('expenses backend down');
    });

    final result = await engine().sync(manual: true);

    expect(result.failedCount, 1);
    expect(result.billsPushedCount, 1);
    expect(result.billsFailedCount, 0);
    expect(result.errorMessage, 'Something went wrong. Please try again.');
    expect(result.hasIssue, isTrue);

    final failedExpense = await db.expenseDao.getById('exp-fail');
    expect(failedExpense!.syncStatus, 'failed');
    expect(failedExpense.retryCount, 1);

    final bill = await db.billDao.getById('bill-ok');
    expect(bill!.syncStatus, 'synced');
  });

  test('switching user clears both cursors and performs full pulls for expenses and bills', () async {
    final expenseSinceCalls = <DateTime?>[];
    final billSinceCalls = <DateTime?>[];
    var expenseCallCount = 0;
    var billCallCount = 0;

    when(() => expenseRemote.fetchUpdatedSince(any()))
        .thenAnswer((invocation) async {
          expenseSinceCalls.add(invocation.positionalArguments[0] as DateTime?);
          expenseCallCount++;
          if (expenseCallCount == 1) {
            return [
              _buildExpense(
                id: 'exp-a',
                updatedAt: DateTime.utc(2025, 1, 2),
                syncStatus: SyncStatus.synced,
              ),
            ];
          }
          return const <Expense>[];
        });
    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((invocation) async {
          billSinceCalls.add(invocation.positionalArguments[0] as DateTime?);
          billCallCount++;
          if (billCallCount == 1) {
            return [
              _buildBill(
                id: 'bill-a',
                updatedAt: DateTime.utc(2025, 1, 3),
                syncStatus: SyncStatus.synced,
              ),
            ];
          }
          return const <RecurringBill>[];
        });

    final syncEngine = engine();
    userId = 'user-a';
    await syncEngine.sync();
    expect(cursorStore.userId, 'user-a');
    expect(cursorStore.lastPulledAtUtc, DateTime.utc(2025, 1, 2));
    expect(cursorStore.lastBillsPulledAtUtc, DateTime.utc(2025, 1, 3));

    userId = 'user-b';
    final result = await syncEngine.sync();

    expect(expenseSinceCalls, [null, null]);
    expect(billSinceCalls, [null, null]);
    expect(result.lastPulledAtUtc, isNull);
    expect(result.lastBillsPulledAtUtc, isNull);
    expect(cursorStore.userId, 'user-b');
    expect(cursorStore.lastPulledAtUtc, isNull);
    expect(cursorStore.lastBillsPulledAtUtc, isNull);
  });

  test('overlapping sync calls share one in-flight run covering expenses and bills', () async {
    final billCompleter = Completer<List<RecurringBill>>();
    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((_) => billCompleter.future);

    final syncEngine = engine();
    final first = syncEngine.sync();
    final second = syncEngine.sync();

    expect(identical(first, second), isTrue);

    await Future<void>.delayed(Duration.zero);
    billCompleter.complete(const <RecurringBill>[]);

    final firstResult = await first;
    final secondResult = await second;

    expect(identical(firstResult, secondResult), isTrue);
    expect(firstResult.didRun, isTrue);
    verify(() => expenseRemote.fetchUpdatedSince(any())).called(1);
    verify(() => billRemote.fetchUpdatedSince(any())).called(1);
  });
}
