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
      ),
    );
  }
}
