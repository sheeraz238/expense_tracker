import 'dart:io';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/bill_dao.dart';
import '../../../core/database/daos/expense_dao.dart';
import '../../../core/errors/app_error_mapper.dart';
import '../../../core/errors/error_logger.dart';
import '../../bills/data/bill_mapper.dart';
import '../../bills/data/bill_remote_data_source.dart';
import '../../bills/domain/recurring_bill.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import 'expense_mapper.dart';
import 'expense_remote_data_source.dart';
import 'sync_cursor_store.dart';

/// Reason a sync run was skipped without contacting the remote backend.
enum SyncSkipReason { unconfigured, signedOut, offline }

/// Outcome of one [SyncEngine.sync] invocation.
class SyncResult {
  const SyncResult({
    required this.didRun,
    this.skipReason,
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.failedCount = 0,
    this.lastPulledAtUtc,
    this.billsPushedCount = 0,
    this.billsPulledCount = 0,
    this.billsFailedCount = 0,
    this.lastBillsPulledAtUtc,
    this.errorMessage,
  });

  const SyncResult.skipped(SyncSkipReason reason)
    : didRun = false,
      skipReason = reason,
      pushedCount = 0,
      pulledCount = 0,
      failedCount = 0,
      lastPulledAtUtc = null,
      billsPushedCount = 0,
      billsPulledCount = 0,
      billsFailedCount = 0,
      lastBillsPulledAtUtc = null,
      errorMessage = null;

  final bool didRun;
  final SyncSkipReason? skipReason;
  final int pushedCount;
  final int pulledCount;
  final int failedCount;

  /// Expenses cursor after the pull. Unchanged when no remote rows returned.
  final DateTime? lastPulledAtUtc;

  final int billsPushedCount;
  final int billsPulledCount;
  final int billsFailedCount;

  /// Bills cursor after the pull. Unchanged when no remote rows returned.
  final DateTime? lastBillsPulledAtUtc;

  /// Combined domain error messages from expenses and bills, if any.
  final String? errorMessage;

  bool get hasIssue =>
      didRun &&
      (failedCount > 0 || billsFailedCount > 0 || errorMessage != null);
}

/// Bidirectional sync engine for expenses, receipts, and recurring bills.
///
/// Push pass runs first, then a Last-Write-Wins delta pull. Expenses and bills
/// are isolated so a failure in one domain does not block the other. All
/// dependencies are injectable for deterministic unit tests.
class SyncEngine {
  SyncEngine({
    required this.expenseDao,
    required this.remoteDataSource,
    required this.billDao,
    required this.billRemoteDataSource,
    required this.cursorStore,
    required this.isConfigured,
    required this.currentUserId,
    required this.isOnline,
    this.receiptFileExists = _defaultReceiptFileExists,
  });

  /// Rows with this many failed attempts are skipped by automatic sync.
  static const int maxAutoRetryCount = 5;
  static const Duration pullOverlapWindow = Duration(seconds: 1);

  final ExpenseDao expenseDao;
  final ExpenseRemoteDataSource remoteDataSource;
  final BillDao billDao;
  final BillRemoteDataSource billRemoteDataSource;
  final SyncCursorStore cursorStore;
  final bool Function() isConfigured;
  final String? Function() currentUserId;
  final Future<bool> Function() isOnline;
  final bool Function(String path) receiptFileExists;

  Future<SyncResult>? _inFlight;

  static bool _defaultReceiptFileExists(String path) => File(path).existsSync();

  /// Runs a sync covering both expenses and bills. Overlapping calls share the
  /// one in-flight run.
  ///
  /// Set [manual] to true to retry failed rows beyond the automatic retry cap.
  Future<SyncResult> sync({bool manual = false}) {
    final existing = _inFlight;
    if (existing != null) {
      return existing;
    }

    late final Future<SyncResult> tracked;
    tracked = _runSync(manual: manual).whenComplete(() {
      if (identical(_inFlight, tracked)) {
        _inFlight = null;
      }
    });
    _inFlight = tracked;
    return tracked;
  }

  Future<SyncResult> _runSync({required bool manual}) async {
    if (!isConfigured()) {
      return const SyncResult.skipped(SyncSkipReason.unconfigured);
    }

    final userId = currentUserId();
    if (userId == null || userId.isEmpty) {
      return const SyncResult.skipped(SyncSkipReason.signedOut);
    }

    bool online;
    try {
      online = await isOnline();
    } catch (_) {
      online = false;
    }
    if (!online) {
      return const SyncResult.skipped(SyncSkipReason.offline);
    }

    // Resolve the shared user association once per run; a user mismatch clears
    // both cursors so both domains perform a full pull.
    SyncCursors cursors;
    try {
      cursors = await cursorStore.prepareForUser(userId);
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sync cursor load failed', error, stackTrace);
      return SyncResult(
        didRun: true,
        errorMessage:
            'Could not read sync state. ${AppErrorMapper.userMessage(error)}',
      );
    }

    _SyncSectionResult expensesResult;
    try {
      expensesResult = await _syncExpenses(
        userId: userId,
        manual: manual,
        cursor: cursors.lastExpensesPulledAtUtc,
      );
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Expense sync failed', error, stackTrace);
      expensesResult = _SyncSectionResult(
        cursor: cursors.lastExpensesPulledAtUtc,
        errorMessage: AppErrorMapper.userMessage(error),
      );
    }

    _SyncSectionResult billsResult;
    try {
      billsResult = await _syncBills(
        userId: userId,
        manual: manual,
        cursor: cursors.lastBillsPulledAtUtc,
      );
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Bill sync failed', error, stackTrace);
      billsResult = _SyncSectionResult(
        cursor: cursors.lastBillsPulledAtUtc,
        errorMessage: AppErrorMapper.userMessage(error),
      );
    }

    return SyncResult(
      didRun: true,
      pushedCount: expensesResult.pushedCount,
      pulledCount: expensesResult.pulledCount,
      failedCount: expensesResult.failedCount,
      lastPulledAtUtc: expensesResult.cursor,
      billsPushedCount: billsResult.pushedCount,
      billsPulledCount: billsResult.pulledCount,
      billsFailedCount: billsResult.failedCount,
      lastBillsPulledAtUtc: billsResult.cursor,
      errorMessage: _combineMessages(
        expensesResult.errorMessage,
        billsResult.errorMessage,
      ),
    );
  }

  Future<_SyncSectionResult> _syncExpenses({
    required String userId,
    required bool manual,
    required DateTime? cursor,
  }) async {
    var pushedCount = 0;
    var pulledCount = 0;
    var failedCount = 0;
    String? errorMessage;
    DateTime? newCursor = cursor;

    // ---------------------------------------------------------------------
    // Push pass: pending queue first.
    // ---------------------------------------------------------------------
    List<ExpenseRow> pendingRows;
    try {
      pendingRows = await expenseDao.getPendingExpenses();
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical(
        'Load pending expenses failed',
        error,
        stackTrace,
      );
      return _SyncSectionResult(
        cursor: cursor,
        errorMessage:
            'Could not load pending expenses. '
            '${AppErrorMapper.userMessage(error)}',
      );
    }

    for (final row in pendingRows) {
      if (!manual && row.retryCount >= maxAutoRetryCount) {
        continue;
      }

      final expectedUpdatedAt = row.updatedAt.toUtc();
      var expense = ExpenseMapper.toDomain(row);
      String? uploadedRemotePath;

      try {
        final needsReceiptUpload =
            !expense.isDeleted &&
            expense.receiptLocalPath != null &&
            expense.receiptRemotePath == null;

        if (needsReceiptUpload) {
          final localPath = expense.receiptLocalPath!;
          if (!receiptFileExists(localPath)) {
            await expenseDao.markSyncFailed(
              id: row.id,
              expectedUpdatedAt: expectedUpdatedAt,
            );
            failedCount++;
            errorMessage ??=
                'A receipt image is missing on this device and could not '
                'be uploaded.';
            continue;
          }

          uploadedRemotePath = await remoteDataSource.uploadReceipt(
            userId: userId,
            expenseId: row.id,
            localPath: localPath,
          );

          // Persist only receipt_remote_path without bumping updated_at so a
          // concurrent local edit is preserved and detected as still pending.
          final persisted = await expenseDao.setReceiptRemotePathIfUnchanged(
            id: row.id,
            expectedUpdatedAt: expectedUpdatedAt,
            receiptRemotePath: uploadedRemotePath,
          );
          if (!persisted) {
            // The row changed locally mid-upload; leave it pending for the
            // next sync rather than pushing a stale snapshot.
            continue;
          }
          expense = expense.copyWith(receiptRemotePath: uploadedRemotePath);
        }

        // Conflict check against the remote row before overwriting it.
        final remote = await remoteDataSource.fetchRemoteExpense(expense.id);
        if (remote != null &&
            remote.updatedAt.toUtc().isAfter(expectedUpdatedAt)) {
          final current = await expenseDao.getById(expense.id);
          final localIsNewer =
              current != null &&
              current.updatedAt.toUtc().isAfter(remote.updatedAt.toUtc());
          if (!localIsNewer) {
            await _applyRemoteExpense(remote);
          }
          continue;
        }

        await remoteDataSource.upsertExpense(expense, userId);
        final markedSynced = await expenseDao.markSyncedIfUnchanged(
          id: row.id,
          expectedUpdatedAt: expectedUpdatedAt,
          receiptRemotePath: uploadedRemotePath ?? expense.receiptRemotePath,
        );
        if (markedSynced) {
          pushedCount++;
        }
      } catch (error, stackTrace) {
        failedCount++;
        ErrorLogger.logTechnical('Expense push failed', error, stackTrace);
        errorMessage ??= AppErrorMapper.userMessage(error);
        try {
          await expenseDao.markSyncFailed(
            id: row.id,
            expectedUpdatedAt: expectedUpdatedAt,
          );
        } catch (_) {
          // Preserve the original push failure.
        }
      }
    }

    // ---------------------------------------------------------------------
    // Pull pass: Last-Write-Wins delta merge.
    // ---------------------------------------------------------------------
    try {
      final since = cursor?.subtract(pullOverlapWindow);
      final remoteRows = await remoteDataSource.fetchUpdatedSince(since);
      DateTime? maxReturnedUpdatedAt;
      for (final remote in remoteRows) {
        final remoteUpdatedAt = remote.updatedAt.toUtc();
        if (maxReturnedUpdatedAt == null ||
            remoteUpdatedAt.isAfter(maxReturnedUpdatedAt)) {
          maxReturnedUpdatedAt = remoteUpdatedAt;
        }

        final local = await expenseDao.getById(remote.id);
        if (local == null || remoteUpdatedAt.isAfter(local.updatedAt.toUtc())) {
          await _applyRemoteExpense(remote);
          pulledCount++;
        }
      }

      // Advance only to the max remote updated_at actually returned. With no
      // rows, keep the existing cursor unchanged.
      if (remoteRows.isNotEmpty && maxReturnedUpdatedAt != null) {
        await cursorStore.saveLastPulledAtUtc(
          userId: userId,
          lastPulledAtUtc: maxReturnedUpdatedAt,
        );
        newCursor = maxReturnedUpdatedAt;
      }
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Expense pull failed', error, stackTrace);
      errorMessage ??= AppErrorMapper.userMessage(error);
    }

    return _SyncSectionResult(
      pushedCount: pushedCount,
      pulledCount: pulledCount,
      failedCount: failedCount,
      cursor: newCursor,
      errorMessage: errorMessage,
    );
  }

  Future<_SyncSectionResult> _syncBills({
    required String userId,
    required bool manual,
    required DateTime? cursor,
  }) async {
    var pushedCount = 0;
    var pulledCount = 0;
    var failedCount = 0;
    String? errorMessage;
    DateTime? newCursor = cursor;

    // ---------------------------------------------------------------------
    // Push pass: pending bills queue first.
    // ---------------------------------------------------------------------
    List<RecurringBillRow> pendingRows;
    try {
      pendingRows = await billDao.getPendingBills();
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Load pending bills failed', error, stackTrace);
      return _SyncSectionResult(
        cursor: cursor,
        errorMessage:
            'Could not load pending bills. '
            '${AppErrorMapper.userMessage(error)}',
      );
    }

    for (final row in pendingRows) {
      if (!manual && row.retryCount >= maxAutoRetryCount) {
        continue;
      }

      final expectedUpdatedAt = row.updatedAt.toUtc();
      final bill = BillMapper.toDomain(row);

      try {
        // Conflict check against the remote row before overwriting it.
        final remote = await billRemoteDataSource.fetchRemoteBill(bill.id);
        if (remote != null &&
            remote.updatedAt.toUtc().isAfter(expectedUpdatedAt)) {
          final current = await billDao.getById(bill.id);
          final localIsNewer =
              current != null &&
              current.updatedAt.toUtc().isAfter(remote.updatedAt.toUtc());
          if (!localIsNewer) {
            await _applyRemoteBill(remote);
          }
          continue;
        }

        await billRemoteDataSource.upsertBill(bill, userId);
        final markedSynced = await billDao.markSyncedIfUnchanged(
          id: row.id,
          expectedUpdatedAt: expectedUpdatedAt,
        );
        if (markedSynced) {
          pushedCount++;
        }
      } catch (error, stackTrace) {
        failedCount++;
        ErrorLogger.logTechnical('Bill push failed', error, stackTrace);
        errorMessage ??= AppErrorMapper.userMessage(error);
        try {
          await billDao.markSyncFailed(
            id: row.id,
            expectedUpdatedAt: expectedUpdatedAt,
          );
        } catch (_) {
          // Preserve the original push failure.
        }
      }
    }

    // ---------------------------------------------------------------------
    // Pull pass: Last-Write-Wins delta merge.
    // ---------------------------------------------------------------------
    try {
      final since = cursor?.subtract(pullOverlapWindow);
      final remoteRows = await billRemoteDataSource.fetchUpdatedSince(since);
      DateTime? maxReturnedUpdatedAt;
      for (final remote in remoteRows) {
        final remoteUpdatedAt = remote.updatedAt.toUtc();
        if (maxReturnedUpdatedAt == null ||
            remoteUpdatedAt.isAfter(maxReturnedUpdatedAt)) {
          maxReturnedUpdatedAt = remoteUpdatedAt;
        }

        final local = await billDao.getById(remote.id);
        if (local == null || remoteUpdatedAt.isAfter(local.updatedAt.toUtc())) {
          await _applyRemoteBill(remote);
          pulledCount++;
        }
      }

      // Advance only to the max remote updated_at actually returned. With no
      // rows, keep the existing cursor unchanged.
      if (remoteRows.isNotEmpty && maxReturnedUpdatedAt != null) {
        await cursorStore.saveBillsCursor(
          userId: userId,
          lastBillsPulledAtUtc: maxReturnedUpdatedAt,
        );
        newCursor = maxReturnedUpdatedAt;
      }
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Bill pull failed', error, stackTrace);
      errorMessage ??= AppErrorMapper.userMessage(error);
    }

    return _SyncSectionResult(
      pushedCount: pushedCount,
      pulledCount: pulledCount,
      failedCount: failedCount,
      cursor: newCursor,
      errorMessage: errorMessage,
    );
  }

  Future<void> _applyRemoteExpense(Expense remote) {
    return expenseDao.applyRemoteExpense(
      ExpenseMapper.toCompanion(
        remote,
        updatedAtUtc: remote.updatedAt.toUtc(),
        syncStatus: SyncStatus.synced,
      ),
    );
  }

  Future<void> _applyRemoteBill(RecurringBill remote) {
    return billDao.applyRemoteBill(
      BillMapper.toCompanion(
        remote,
        updatedAtUtc: remote.updatedAt.toUtc(),
        syncStatus: SyncStatus.synced,
      ),
    );
  }

  static String? _combineMessages(String? expensesError, String? billsError) {
    if (expensesError == null) {
      return billsError;
    }
    if (billsError == null) {
      return expensesError;
    }
    return '$expensesError | $billsError';
  }
}

class _SyncSectionResult {
  const _SyncSectionResult({
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.failedCount = 0,
    this.cursor,
    this.errorMessage,
  });

  final int pushedCount;
  final int pulledCount;
  final int failedCount;
  final DateTime? cursor;
  final String? errorMessage;
}
