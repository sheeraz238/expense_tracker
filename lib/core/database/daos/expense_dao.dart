import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'expense_dao.g.dart';

/// Data Access Object for offline-first expense persistence.
@DriftAccessor(tables: [Expenses])
class ExpenseDao extends DatabaseAccessor<AppDatabase> with _$ExpenseDaoMixin {
  ExpenseDao(super.attachedDatabase);

  /// Emits all active (non-deleted) expenses sorted newest `expenseDate` first.
  Stream<List<ExpenseRow>> watchActiveExpenses() {
    return (select(expenses)
          ..where((tbl) => tbl.isDeleted.equals(false))
          ..orderBy([
            (tbl) => OrderingTerm.desc(tbl.expenseDate),
            (tbl) => OrderingTerm.desc(tbl.updatedAt),
          ]))
        .watch();
  }

  /// Watches the count of rows waiting to be synced (`sync_status = 'pending'`).
  Stream<int> watchPendingSyncCount() {
    final countExpr = expenses.id.count();
    final query = selectOnly(expenses)
      ..addColumns([countExpr])
      ..where(expenses.syncStatus.equals('pending'));
    return query.map((row) => row.read(countExpr) ?? 0).watchSingle();
  }

  /// Watches the count of rows whose latest sync attempt failed.
  Stream<int> watchFailedSyncCount() {
    final countExpr = expenses.id.count();
    final query = selectOnly(expenses)
      ..addColumns([countExpr])
      ..where(expenses.syncStatus.equals('failed'));
    return query.map((row) => row.read(countExpr) ?? 0).watchSingle();
  }

  /// Watches the count of all rows that still need to be pushed.
  Stream<int> watchUnsyncedCount() {
    final countExpr = expenses.id.count();
    final query = selectOnly(expenses)
      ..addColumns([countExpr])
      ..where(expenses.syncStatus.isNotIn(const ['synced']));
    return query.map((row) => row.read(countExpr) ?? 0).watchSingle();
  }

  /// Fetches a row by primary key regardless of `isDeleted` state.
  Future<ExpenseRow?> getById(String id) {
    return (select(
      expenses,
    )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
  }

  /// Inserts a new expense or updates the existing row on primary key conflict.
  Future<void> upsertExpense(ExpensesCompanion entry) {
    return into(expenses).insertOnConflictUpdate(entry);
  }

  /// Returns all rows that still need to be pushed, oldest first.
  Future<List<ExpenseRow>> getPendingExpenses() {
    return (select(expenses)
          ..where((tbl) => tbl.syncStatus.isNotIn(const ['synced']))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.updatedAt)]))
        .get();
  }

  /// Soft-deletes an expense without physically removing it from SQLite.
  Future<int> softDeleteExpense(String id, {required DateTime updatedAtUtc}) {
    return (update(expenses)..where((tbl) => tbl.id.equals(id))).write(
      ExpensesCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(updatedAtUtc.toUtc()),
        syncStatus: const Value('pending'),
      ),
    );
  }

  /// Persists a newly uploaded receipt path without changing `updatedAt`.
  ///
  /// Returns `true` only when the row still has [expectedUpdatedAt]. This lets
  /// the sync engine safely persist the path mid-upload while preserving a
  /// concurrent local edit as `pending`.
  Future<bool> setReceiptRemotePathIfUnchanged({
    required String id,
    required DateTime expectedUpdatedAt,
    required String receiptRemotePath,
  }) async {
    final updated =
        await (update(expenses)..where(
              (tbl) =>
                  tbl.id.equals(id) &
                  tbl.updatedAt.equals(
                    expectedUpdatedAt.toUtc().millisecondsSinceEpoch,
                  ),
            ))
            .write(
              ExpensesCompanion(receiptRemotePath: Value(receiptRemotePath)),
            );
    return updated > 0;
  }

  /// Marks a row synced only if its local `updated_at` still matches.
  ///
  /// Returns `true` when the row was updated. Resets `retry_count` to zero and
  /// optionally stores [receiptRemotePath].
  Future<bool> markSyncedIfUnchanged({
    required String id,
    required DateTime expectedUpdatedAt,
    String? receiptRemotePath,
  }) async {
    final companion = ExpensesCompanion(
      syncStatus: const Value('synced'),
      retryCount: const Value(0),
      receiptRemotePath: receiptRemotePath == null
          ? const Value.absent()
          : Value(receiptRemotePath),
    );
    final updated =
        await (update(expenses)..where(
              (tbl) =>
                  tbl.id.equals(id) &
                  tbl.updatedAt.equals(
                    expectedUpdatedAt.toUtc().millisecondsSinceEpoch,
                  ),
            ))
            .write(companion);
    return updated > 0;
  }

  /// Marks a row failed and increments `retry_count` only if unchanged.
  Future<bool> markSyncFailed({
    required String id,
    required DateTime expectedUpdatedAt,
  }) async {
    final updated = await customUpdate(
      'UPDATE expenses '
      'SET sync_status = ?, retry_count = retry_count + 1 '
      'WHERE id = ? AND updated_at = ?',
      updates: {expenses},
      updateKind: UpdateKind.update,
      variables: [
        Variable<String>('failed'),
        Variable<String>(id),
        Variable<int>(expectedUpdatedAt.toUtc().millisecondsSinceEpoch),
      ],
    );
    return updated > 0;
  }

  /// Upserts a pulled remote expense as `synced` with `retry_count = 0`.
  ///
  /// The local-only `receipt_local_path` is preserved only when the incoming
  /// [ExpensesCompanion] keeps the same non-null `receipt_remote_path` as the
  /// existing local row.
  Future<void> applyRemoteExpense(ExpensesCompanion incoming) async {
    final id = incoming.id.value;
    final existing = await getById(id);
    final incomingRemotePath = incoming.receiptRemotePath.present
        ? incoming.receiptRemotePath.value
        : null;
    final preserveLocalPath =
        existing != null &&
        incomingRemotePath != null &&
        existing.receiptRemotePath == incomingRemotePath;
    final normalized = incoming.copyWith(
      receiptLocalPath: Value(
        preserveLocalPath ? existing.receiptLocalPath : null,
      ),
      receiptRemotePath: Value(incomingRemotePath),
      syncStatus: const Value('synced'),
      retryCount: const Value(0),
    );
    await into(expenses).insertOnConflictUpdate(normalized);
  }
}
