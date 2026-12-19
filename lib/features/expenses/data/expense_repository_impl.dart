import '../../../core/database/daos/expense_dao.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import '../domain/expense_repository.dart';
import 'expense_mapper.dart';

/// Offline-first [ExpenseRepository] backed by Drift (SQLite).
///
/// Every local write records `syncStatus = pending` with a fresh UTC
/// `updatedAt` timestamp. Rows are never hard-deleted here.
class ExpenseRepositoryImpl implements ExpenseRepository {
  ExpenseRepositoryImpl(this._expenseDao);

  final ExpenseDao _expenseDao;

  @override
  Stream<List<Expense>> watchExpenses() {
    return _expenseDao.watchActiveExpenses().map(
      (rows) => rows.map(ExpenseMapper.toDomain).toList(growable: false),
    );
  }

  @override
  Future<void> addExpense(Expense expense) {
    return _expenseDao.upsertExpense(
      ExpenseMapper.toCompanion(
        expense,
        updatedAtUtc: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
        isDeletedOverride: false,
      ),
    );
  }

  @override
  Future<void> updateExpense(Expense expense) async {
    final existing = await _expenseDao.getById(expense.id);
    if (existing == null) {
      throw StateError('Cannot update missing expense: ${expense.id}');
    }
    await _expenseDao.upsertExpense(
      ExpenseMapper.toCompanion(
        expense,
        updatedAtUtc: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      ),
    );
  }

  @override
  Future<void> softDeleteExpense(String id) async {
    await _expenseDao.softDeleteExpense(
      id,
      updatedAtUtc: DateTime.now().toUtc(),
    );
  }
}
