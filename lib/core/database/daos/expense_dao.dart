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
}
