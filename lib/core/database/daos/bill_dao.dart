import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'bill_dao.g.dart';

/// Data Access Object for offline-first recurring bill persistence.
@DriftAccessor(tables: [RecurringBills])
class BillDao extends DatabaseAccessor<AppDatabase> with _$BillDaoMixin {
  BillDao(super.attachedDatabase);

  /// Emits all non-deleted bills (including paused ones), ordered by due day.
  Stream<List<RecurringBillRow>> watchBills() {
    return (select(recurringBills)
          ..where((tbl) => tbl.isDeleted.equals(false))
          ..orderBy([
            (tbl) => OrderingTerm.asc(tbl.dueDayOfMonth),
            (tbl) => OrderingTerm.asc(tbl.title),
          ]))
        .watch();
  }

  /// Fetches a row by primary key regardless of its `isDeleted` state.
  Future<RecurringBillRow?> getById(String id) {
    return (select(
      recurringBills,
    )..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
  }

  /// Inserts a new bill or updates the existing row on primary key conflict.
  Future<void> upsertBill(RecurringBillsCompanion entry) {
    return into(recurringBills).insertOnConflictUpdate(entry);
  }

  /// Soft-deletes a bill without physically removing it from SQLite.
  Future<int> softDeleteBill(String id, {required DateTime updatedAtUtc}) {
    return (update(recurringBills)..where((tbl) => tbl.id.equals(id))).write(
      RecurringBillsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(updatedAtUtc.toUtc()),
        syncStatus: const Value('pending'),
        retryCount: const Value(0),
      ),
    );
  }

  /// Watches the count of rows waiting to be synced (`sync_status != 'synced'`).
  Stream<int> watchUnsyncedBillCount() {
    final countExpr = recurringBills.id.count();
    final query = selectOnly(recurringBills)
      ..addColumns([countExpr])
      ..where(recurringBills.syncStatus.isNotIn(const ['synced']));
    return query.map((row) => row.read(countExpr) ?? 0).watchSingle();
  }

  /// Watches the count of rows whose latest sync attempt failed.
  Stream<int> watchFailedBillCount() {
    final countExpr = recurringBills.id.count();
    final query = selectOnly(recurringBills)
      ..addColumns([countExpr])
      ..where(recurringBills.syncStatus.equals('failed'));
    return query.map((row) => row.read(countExpr) ?? 0).watchSingle();
  }

  /// Returns all rows that still need to be pushed, oldest first.
  Future<List<RecurringBillRow>> getPendingBills() {
    return (select(recurringBills)
          ..where((tbl) => tbl.syncStatus.isNotIn(const ['synced']))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.updatedAt)]))
        .get();
  }

  /// Marks a row synced only if its local `updated_at` still matches.
  ///
  /// Returns `true` when the row was updated. Resets `retry_count` to zero.
  Future<bool> markSyncedIfUnchanged({
    required String id,
    required DateTime expectedUpdatedAt,
  }) async {
    final updated =
        await (update(recurringBills)..where(
              (tbl) =>
                  tbl.id.equals(id) &
                  tbl.updatedAt.equals(
                    expectedUpdatedAt.toUtc().millisecondsSinceEpoch,
                  ),
            ))
            .write(
              const RecurringBillsCompanion(
                syncStatus: Value('synced'),
                retryCount: Value(0),
              ),
            );
    return updated > 0;
  }

  /// Marks a row failed and increments `retry_count` only if unchanged.
  Future<bool> markSyncFailed({
    required String id,
    required DateTime expectedUpdatedAt,
  }) async {
    final updated = await customUpdate(
      'UPDATE recurring_bills '
      'SET sync_status = ?, retry_count = retry_count + 1 '
      'WHERE id = ? AND updated_at = ?',
      updates: {recurringBills},
      updateKind: UpdateKind.update,
      variables: [
        Variable<String>('failed'),
        Variable<String>(id),
        Variable<int>(expectedUpdatedAt.toUtc().millisecondsSinceEpoch),
      ],
    );
    return updated > 0;
  }

  /// Upserts a pulled remote bill as `synced` with `retry_count = 0`.
  Future<void> applyRemoteBill(RecurringBillsCompanion incoming) async {
    final normalized = incoming.copyWith(
      syncStatus: const Value('synced'),
      retryCount: const Value(0),
    );
    await into(recurringBills).insertOnConflictUpdate(normalized);
  }
}
