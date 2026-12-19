import 'dart:io';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/expense_dao.dart';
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
    this.errorMessage,
  });

  const SyncResult.skipped(SyncSkipReason reason)
    : didRun = false,
      skipReason = reason,
      pushedCount = 0,
      pulledCount = 0,
      failedCount = 0,
      lastPulledAtUtc = null,
      errorMessage = null;

  final bool didRun;
  final SyncSkipReason? skipReason;
  final int pushedCount;
  final int pulledCount;
  final int failedCount;

  /// Cursor after the pull. Unchanged when no remote rows were returned.
  final DateTime? lastPulledAtUtc;

  final String? errorMessage;

  bool get hasIssue => didRun && (failedCount > 0 || errorMessage != null);
}

/// Bidirectional sync engine for expenses and private receipt uploads.
///
/// Push pass runs first, then a Last-Write-Wins delta pull. All dependencies are
/// injectable for deterministic unit tests.
class SyncEngine {
  SyncEngine({
    required this.expenseDao,
    required this.remoteDataSource,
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
  final SyncCursorStore cursorStore;
  final bool Function() isConfigured;
  final String? Function() currentUserId;
  final Future<bool> Function() isOnline;
  final bool Function(String path) receiptFileExists;

  Future<SyncResult>? _inFlight;

  static bool _defaultReceiptFileExists(String path) => File(path).existsSync();

  /// Runs a sync. Overlapping calls share the in-flight run.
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

    DateTime? cursor;
    try {
      cursor = await cursorStore.prepareForUser(userId);
    } catch (error) {
      return SyncResult(
        didRun: true,
        errorMessage: 'Could not read sync cursor: $error',
      );
    }

    var pushedCount = 0;
    var pulledCount = 0;
    var failedCount = 0;
    String? firstError;

    // ---------------------------------------------------------------------
    // Push pass: pending queue first.
    // ---------------------------------------------------------------------
    List<ExpenseRow> pendingRows;
    try {
      pendingRows = await expenseDao.getPendingExpenses();
    } catch (error) {
      return SyncResult(
        didRun: true,
        errorMessage: 'Could not load pending expenses: $error',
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
            firstError ??= 'Receipt file is missing for expense ${row.id}.';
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
            await _applyRemote(remote);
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
      } catch (error) {
        failedCount++;
        firstError ??= error.toString();
        await expenseDao.markSyncFailed(
          id: row.id,
          expectedUpdatedAt: expectedUpdatedAt,
        );
      }
    }

    // ---------------------------------------------------------------------
    // Pull pass: Last-Write-Wins delta merge.
    // ---------------------------------------------------------------------
    DateTime? newCursor = cursor;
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
          await _applyRemote(remote);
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
    } catch (error) {
      firstError ??= error.toString();
    }

    return SyncResult(
      didRun: true,
      pushedCount: pushedCount,
      pulledCount: pulledCount,
      failedCount: failedCount,
      lastPulledAtUtc: newCursor,
      errorMessage: firstError,
    );
  }

  Future<void> _applyRemote(Expense remote) {
    return expenseDao.applyRemoteExpense(
      ExpenseMapper.toCompanion(
        remote,
        updatedAtUtc: remote.updatedAt.toUtc(),
        syncStatus: SyncStatus.synced,
      ),
    );
  }
}
