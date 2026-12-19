import 'dart:async';

import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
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

class MockExpenseRemoteDataSource extends Mock
    implements ExpenseRemoteDataSource {}

class MockBillRemoteDataSource extends Mock implements BillRemoteDataSource {}

Expense _buildExpense({
  String id = 'exp-1',
  String title = 'Coffee',
  int amountMinor = 1250,
  CurrencyCode currency = CurrencyCode.USD,
  ExpenseCategory category = ExpenseCategory.food,
  DateTime? expenseDate,
  String? receiptLocalPath,
  String? receiptRemotePath,
  DateTime? warrantyExpiresAt,
  bool isDeleted = false,
  DateTime? updatedAt,
  SyncStatus syncStatus = SyncStatus.pending,
  int retryCount = 0,
}) {
  return Expense(
    id: id,
    title: title,
    amountMinor: amountMinor,
    currency: currency,
    category: category,
    expenseDate: expenseDate ?? DateTime.utc(2026, 12, 18, 10),
    receiptLocalPath: receiptLocalPath,
    receiptRemotePath: receiptRemotePath,
    warrantyExpiresAt: warrantyExpiresAt,
    isDeleted: isDeleted,
    updatedAt: updatedAt ?? DateTime.utc(2026, 12, 19, 10),
    syncStatus: syncStatus,
    retryCount: retryCount,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_buildExpense());
  });

  late AppDatabase db;
  late MockExpenseRemoteDataSource remote;
  late MockBillRemoteDataSource billRemote;
  late InMemorySyncCursorStore cursorStore;
  late bool configured;
  late String? userId;
  late bool online;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    remote = MockExpenseRemoteDataSource();
    billRemote = MockBillRemoteDataSource();
    cursorStore = InMemorySyncCursorStore();
    configured = true;
    userId = 'user-1';
    online = true;

    when(() => remote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => const <Expense>[]);
    when(() => billRemote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => const <RecurringBill>[]);
  });

  tearDown(() async {
    await db.close();
  });

  SyncEngine engine({bool Function(String path)? receiptFileExists}) {
    return SyncEngine(
      expenseDao: db.expenseDao,
      remoteDataSource: remote,
      billDao: db.billDao,
      billRemoteDataSource: billRemote,
      cursorStore: cursorStore,
      isConfigured: () => configured,
      currentUserId: () => userId,
      isOnline: () async => online,
      receiptFileExists: receiptFileExists ?? (_) => true,
    );
  }

  Future<void> seed(Expense expense) {
    return db.expenseDao.upsertExpense(
      ExpenseMapper.toCompanion(
        expense,
        updatedAtUtc: expense.updatedAt.toUtc(),
        syncStatus: expense.syncStatus,
      ),
    );
  }

  test('skips cleanly when unconfigured, signed out, or offline', () async {
    final syncEngine = engine();

    configured = false;
    var result = await syncEngine.sync();
    expect(result.didRun, isFalse);
    expect(result.skipReason, SyncSkipReason.unconfigured);

    configured = true;
    userId = null;
    result = await syncEngine.sync();
    expect(result.didRun, isFalse);
    expect(result.skipReason, SyncSkipReason.signedOut);

    userId = 'user-1';
    online = false;
    result = await syncEngine.sync();
    expect(result.didRun, isFalse);
    expect(result.skipReason, SyncSkipReason.offline);

    verifyNever(() => remote.fetchUpdatedSince(any()));
    verifyNever(() => remote.fetchRemoteExpense(any()));
    verifyNever(() => remote.upsertExpense(any(), any()));
    verifyNever(
      () => remote.uploadReceipt(
        userId: any(named: 'userId'),
        expenseId: any(named: 'expenseId'),
        localPath: any(named: 'localPath'),
      ),
    );
  });

  test(
    'uploads receipt before row upsert, persists path, and marks synced',
    () async {
      final expense = _buildExpense(
        id: 'exp-r',
        receiptLocalPath: '/tmp/r.jpg',
      );
      await seed(expense);

      final events = <String>[];
      Expense? pushedExpense;
      when(
        () => remote.uploadReceipt(
          userId: 'user-1',
          expenseId: 'exp-r',
          localPath: '/tmp/r.jpg',
        ),
      ).thenAnswer((_) async {
        events.add('uploadReceipt');
        return 'user-1/exp-r.jpg';
      });
      when(() => remote.fetchRemoteExpense('exp-r')).thenAnswer((_) async {
        events.add('fetchRemoteExpense');
        return null;
      });
      when(() => remote.upsertExpense(any(), 'user-1'))
          .thenAnswer((invocation) async {
            events.add('upsertExpense');
            pushedExpense = invocation.positionalArguments[0] as Expense;
          });

      final result = await engine().sync(manual: true);

      expect(result.didRun, isTrue);
      expect(result.pushedCount, 1);
      expect(result.failedCount, 0);
      expect(result.hasIssue, isFalse);

      expect(events, ['uploadReceipt', 'fetchRemoteExpense', 'upsertExpense']);
      expect(pushedExpense, isNotNull);
      expect(pushedExpense!.receiptRemotePath, 'user-1/exp-r.jpg');
      expect(pushedExpense!.receiptLocalPath, '/tmp/r.jpg');

      final row = await db.expenseDao.getById('exp-r');
      expect(row, isNotNull);
      expect(row!.syncStatus, 'synced');
      expect(row.retryCount, 0);
      expect(row.receiptRemotePath, 'user-1/exp-r.jpg');
      expect(row.receiptLocalPath, '/tmp/r.jpg');
      expect(row.updatedAt, expense.updatedAt);
    },
  );

  test('merges newer remote row during push instead of overwriting', () async {
    final local = _buildExpense(
      id: 'exp-conflict',
      title: 'Local Title',
      receiptLocalPath: '/local/receipt.jpg',
      receiptRemotePath: 'user-1/exp-conflict.jpg',
      updatedAt: DateTime.utc(2026, 12, 19, 10),
    );
    final remoteRow = _buildExpense(
      id: 'exp-conflict',
      title: 'Remote Title',
      receiptRemotePath: 'user-1/exp-conflict.jpg',
      updatedAt: DateTime.utc(2026, 12, 19, 11),
      syncStatus: SyncStatus.synced,
    );
    await seed(local);

    when(() => remote.fetchRemoteExpense('exp-conflict'))
        .thenAnswer((_) async => remoteRow);

    final result = await engine().sync(manual: true);

    expect(result.pushedCount, 0);
    expect(result.failedCount, 0);
    verifyNever(() => remote.upsertExpense(any(), any()));

    final row = await db.expenseDao.getById('exp-conflict');
    expect(row, isNotNull);
    expect(row!.title, 'Remote Title');
    expect(row.syncStatus, 'synced');
    expect(row.updatedAt, remoteRow.updatedAt);
    expect(row.receiptLocalPath, '/local/receipt.jpg');
    expect(row.receiptRemotePath, 'user-1/exp-conflict.jpg');
  });

  test(
    'failure increments retry_count and continues with later rows',
    () async {
      final failing = _buildExpense(
        id: 'bad',
        updatedAt: DateTime.utc(2026, 12, 19, 9),
      );
      final succeeding = _buildExpense(
        id: 'good',
        updatedAt: DateTime.utc(2026, 12, 19, 10),
      );
      await seed(failing);
      await seed(succeeding);

      when(() => remote.fetchRemoteExpense(any()))
          .thenAnswer((_) async => null);
      when(() => remote.upsertExpense(any(), any()))
          .thenAnswer((invocation) async {
            final expense = invocation.positionalArguments[0] as Expense;
            if (expense.id == 'bad') {
              throw Exception('network down');
            }
          });

      final result = await engine().sync(manual: true);

      expect(result.failedCount, 1);
      expect(result.pushedCount, 1);
      expect(result.hasIssue, isTrue);

      final badRow = await db.expenseDao.getById('bad');
      expect(badRow!.syncStatus, 'failed');
      expect(badRow.retryCount, 1);

      final goodRow = await db.expenseDao.getById('good');
      expect(goodRow!.syncStatus, 'synced');
      expect(goodRow.retryCount, 0);
    },
  );

  test('delta pull applies remote rows but never clobbers newer local pending edit', () async {
    final localEdit = _buildExpense(
      id: 'exp-local',
      title: 'Local Edit',
      updatedAt: DateTime.utc(2026, 12, 19, 12),
      retryCount: 5,
    );
    await seed(localEdit);

    final remoteOlderSoftDelete = _buildExpense(
      id: 'exp-local',
      title: 'Old Remote',
      isDeleted: true,
      updatedAt: DateTime.utc(2026, 12, 19, 11),
      syncStatus: SyncStatus.synced,
    );
    final remoteNew = _buildExpense(
      id: 'exp-remote',
      title: 'Remote New',
      updatedAt: DateTime.utc(2026, 12, 19, 13),
      syncStatus: SyncStatus.synced,
    );
    when(() => remote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => [remoteOlderSoftDelete, remoteNew]);

    final result = await engine().sync(manual: false);

    expect(result.failedCount, 0);
    expect(result.pulledCount, 1);

    final preserved = await db.expenseDao.getById('exp-local');
    expect(preserved, isNotNull);
    expect(preserved!.title, 'Local Edit');
    expect(preserved.isDeleted, isFalse);
    expect(preserved.syncStatus, 'pending');
    expect(preserved.updatedAt, localEdit.updatedAt);

    final applied = await db.expenseDao.getById('exp-remote');
    expect(applied, isNotNull);
    expect(applied!.title, 'Remote New');
    expect(applied.syncStatus, 'synced');
    expect(applied.retryCount, 0);
  });

  test('concurrent local edit during receipt upload stays pending', () async {
    final original = _buildExpense(
      id: 'exp-concurrent',
      title: 'Original',
      receiptLocalPath: '/tmp/receipt.jpg',
      updatedAt: DateTime.utc(2026, 12, 19, 10),
    );
    await seed(original);

    when(
      () => remote.uploadReceipt(
        userId: 'user-1',
        expenseId: 'exp-concurrent',
        localPath: '/tmp/receipt.jpg',
      ),
    ).thenAnswer((_) async {
      final edited = original.copyWith(
        title: 'Edited During Upload',
        updatedAt: DateTime.utc(2026, 12, 19, 10, 5),
      );
      await seed(edited);
      return 'user-1/exp-concurrent.jpg';
    });

    final result = await engine().sync(manual: true);

    expect(result.pushedCount, 0);
    expect(result.failedCount, 0);
    verifyNever(() => remote.upsertExpense(any(), any()));

    final row = await db.expenseDao.getById('exp-concurrent');
    expect(row, isNotNull);
    expect(row!.title, 'Edited During Upload');
    expect(row.syncStatus, 'pending');
    expect(row.updatedAt, DateTime.utc(2026, 12, 19, 10, 5));
  });

  test('overlapping sync calls share one in-flight run', () async {
    final completer = Completer<List<Expense>>();
    when(() => remote.fetchUpdatedSince(any()))
        .thenAnswer((_) => completer.future);

    final syncEngine = engine();
    final first = syncEngine.sync();
    final second = syncEngine.sync();

    await Future<void>.delayed(Duration.zero);
    completer.complete(const <Expense>[]);

    final firstResult = await first;
    final secondResult = await second;

    expect(identical(first, second), isTrue);
    expect(identical(firstResult, secondResult), isTrue);
    verify(() => remote.fetchUpdatedSince(any())).called(1);
  });

  test('switching user resets cursor and performs a full pull', () async {
    final remoteForA = _buildExpense(
      id: 'exp-a',
      updatedAt: DateTime.utc(2025, 1, 2),
      syncStatus: SyncStatus.synced,
    );
    final sinceCalls = <DateTime?>[];
    when(() => remote.fetchUpdatedSince(any())).thenAnswer((invocation) async {
      final since = invocation.positionalArguments[0] as DateTime?;
      sinceCalls.add(since);
      if (sinceCalls.length == 1) {
        return [remoteForA];
      }
      return const <Expense>[];
    });

    final syncEngine = engine();
    userId = 'user-a';
    await syncEngine.sync();
    expect(cursorStore.userId, 'user-a');
    expect(cursorStore.lastPulledAtUtc, DateTime.utc(2025, 1, 2));

    userId = 'user-b';
    await syncEngine.sync();

    expect(sinceCalls, [null, null]);
    expect(cursorStore.userId, 'user-b');
    expect(cursorStore.lastPulledAtUtc, isNull);
  });

  test(
    'pull cursor advances to max returned updated_at, not client time',
    () async {
      await cursorStore.prepareForUser('user-1');
      await cursorStore.saveLastPulledAtUtc(
        userId: 'user-1',
        lastPulledAtUtc: DateTime.utc(2025, 1, 1),
      );

      final remoteRows = [
        _buildExpense(
          id: 'r1',
          updatedAt: DateTime.utc(2025, 1, 2, 8),
          syncStatus: SyncStatus.synced,
        ),
        _buildExpense(
          id: 'r2',
          updatedAt: DateTime.utc(2025, 1, 2, 12),
          syncStatus: SyncStatus.synced,
        ),
        _buildExpense(
          id: 'r3',
          updatedAt: DateTime.utc(2025, 1, 2, 10),
          syncStatus: SyncStatus.synced,
        ),
      ];
      when(() => remote.fetchUpdatedSince(any()))
          .thenAnswer((_) async => remoteRows);

      final result = await engine().sync();

      final expectedMax = DateTime.utc(2025, 1, 2, 12);
      expect(result.lastPulledAtUtc, expectedMax);
      expect(cursorStore.lastPulledAtUtc, expectedMax);

      final sinceArg =
          verify(() => remote.fetchUpdatedSince(captureAny())).captured.single
              as DateTime?;
      expect(sinceArg, DateTime.utc(2024, 12, 31, 23, 59, 59));
    },
  );

  test('pull with zero remote rows keeps existing cursor unchanged', () async {
    await cursorStore.prepareForUser('user-1');
    final existingCursor = DateTime.utc(2025, 5, 5, 5);
    await cursorStore.saveLastPulledAtUtc(
      userId: 'user-1',
      lastPulledAtUtc: existingCursor,
    );
    when(() => remote.fetchUpdatedSince(any()))
        .thenAnswer((_) async => const <Expense>[]);

    final result = await engine().sync();

    expect(result.lastPulledAtUtc, existingCursor);
    expect(cursorStore.lastPulledAtUtc, existingCursor);
  });

  test(
    'automatic sync skips retryCount >= 5 but manual sync retries',
    () async {
      await seed(_buildExpense(id: 'exp-retry', retryCount: 5));
      when(() => remote.fetchRemoteExpense(any()))
          .thenAnswer((_) async => null);
      when(() => remote.upsertExpense(any(), any())).thenAnswer((_) async {});

      final syncEngine = engine();
      var result = await syncEngine.sync();
      expect(result.didRun, isTrue);
      expect(result.pushedCount, 0);
      verifyNever(() => remote.upsertExpense(any(), any()));

      result = await syncEngine.sync(manual: true);
      expect(result.pushedCount, 1);
      verify(() => remote.upsertExpense(any(), any())).called(1);

      final row = await db.expenseDao.getById('exp-retry');
      expect(row!.syncStatus, 'synced');
      expect(row.retryCount, 0);
    },
  );

  test('missing local receipt file marks only that row failed', () async {
    await seed(
      _buildExpense(
        id: 'missing',
        receiptLocalPath: '/missing.jpg',
        updatedAt: DateTime.utc(2026, 12, 19, 9),
      ),
    );
    await seed(
      _buildExpense(id: 'later', updatedAt: DateTime.utc(2026, 12, 19, 10)),
    );
    when(() => remote.fetchRemoteExpense(any())).thenAnswer((_) async => null);
    when(() => remote.upsertExpense(any(), any())).thenAnswer((_) async {});

    final result = await engine(
      receiptFileExists: (path) => path != '/missing.jpg',
    ).sync(manual: true);

    expect(result.failedCount, 1);
    expect(result.pushedCount, 1);
    verifyNever(
      () => remote.uploadReceipt(
        userId: any(named: 'userId'),
        expenseId: any(named: 'expenseId'),
        localPath: any(named: 'localPath'),
      ),
    );

    final missing = await db.expenseDao.getById('missing');
    expect(missing!.syncStatus, 'failed');
    expect(missing.retryCount, 1);

    final later = await db.expenseDao.getById('later');
    expect(later!.syncStatus, 'synced');
  });

  test(
    'setReceiptRemotePathIfUnchanged updates path without bumping updatedAt',
    () async {
      final timestamp = DateTime.utc(2026, 12, 19, 10);
      await seed(
        _buildExpense(
          id: 'exp-path',
          receiptLocalPath: '/local/receipt.jpg',
          updatedAt: timestamp,
        ),
      );

      final persisted = await db.expenseDao.setReceiptRemotePathIfUnchanged(
        id: 'exp-path',
        expectedUpdatedAt: timestamp,
        receiptRemotePath: 'user-1/exp-path.jpg',
      );
      expect(persisted, isTrue);

      final afterPath = await db.expenseDao.getById('exp-path');
      expect(afterPath!.receiptRemotePath, 'user-1/exp-path.jpg');
      expect(afterPath.receiptLocalPath, '/local/receipt.jpg');
      expect(afterPath.updatedAt, timestamp);
      expect(afterPath.syncStatus, 'pending');

      final marked = await db.expenseDao.markSyncedIfUnchanged(
        id: 'exp-path',
        expectedUpdatedAt: timestamp,
        receiptRemotePath: 'user-1/exp-path.jpg',
      );
      expect(marked, isTrue);
      final afterSync = await db.expenseDao.getById('exp-path');
      expect(afterSync!.syncStatus, 'synced');
      expect(afterSync.updatedAt, timestamp);
    },
  );

  test('applyRemoteExpense preserves local receipt path only for unchanged remote path', () async {
    final timestamp = DateTime.utc(2026, 12, 19, 10);
    await seed(
      _buildExpense(
        id: 'exp-remote-local',
        receiptLocalPath: '/local/receipt.jpg',
        receiptRemotePath: 'user-1/exp-remote-local.jpg',
        updatedAt: timestamp,
        syncStatus: SyncStatus.synced,
      ),
    );

    final sameRemotePath = _buildExpense(
      id: 'exp-remote-local',
      title: 'Updated Title',
      receiptRemotePath: 'user-1/exp-remote-local.jpg',
      updatedAt: DateTime.utc(2026, 12, 19, 11),
      syncStatus: SyncStatus.synced,
    );
    await db.expenseDao.applyRemoteExpense(
      ExpenseMapper.toCompanion(
        sameRemotePath,
        updatedAtUtc: sameRemotePath.updatedAt,
        syncStatus: SyncStatus.synced,
      ),
    );
    var row = await db.expenseDao.getById('exp-remote-local');
    expect(row!.receiptLocalPath, '/local/receipt.jpg');

    final changedRemotePath = sameRemotePath.copyWith(
      receiptRemotePath: 'user-1/new-path.jpg',
      updatedAt: DateTime.utc(2026, 12, 19, 12),
    );
    await db.expenseDao.applyRemoteExpense(
      ExpenseMapper.toCompanion(
        changedRemotePath,
        updatedAtUtc: changedRemotePath.updatedAt,
        syncStatus: SyncStatus.synced,
      ),
    );
    row = await db.expenseDao.getById('exp-remote-local');
    expect(row!.receiptLocalPath, isNull);
    expect(row.receiptRemotePath, 'user-1/new-path.jpg');
  });
}
