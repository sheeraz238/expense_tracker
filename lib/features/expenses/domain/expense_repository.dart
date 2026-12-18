import 'expense.dart';

/// Contract for reading and mutating expenses offline-first.
///
/// Pure Dart only.
abstract class ExpenseRepository {
  /// Emits all active (non-deleted) expenses sorted by date descending.
  Stream<List<Expense>> watchExpenses();

  /// Persists a newly created expense.
  Future<void> addExpense(Expense expense);

  /// Replaces an existing expense with an updated version.
  Future<void> updateExpense(Expense expense);

  /// Marks an expense as soft-deleted (`isDeleted = true`, `syncStatus = pending`).
  Future<void> softDeleteExpense(String id);
}
