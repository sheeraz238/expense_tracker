import 'dart:async';

import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import '../domain/expense_repository.dart';

/// In-memory [ExpenseRepository] used before Drift persistence (Phase 3).
///
/// Emits active (non-deleted) expenses sorted by `expenseDate` descending and
/// `updatedAt` descending whenever records change.
class InMemoryExpenseRepository implements ExpenseRepository {
  InMemoryExpenseRepository({List<Expense> initialExpenses = const []}) {
    for (final expense in initialExpenses) {
      _items[expense.id] = expense;
    }
    _controller = StreamController<List<Expense>>.broadcast(onListen: _emit);
  }

  final Map<String, Expense> _items = {};
  late final StreamController<List<Expense>> _controller;

  /// Exposes all rows including soft-deleted ones for testing and verification.
  List<Expense> get allRecords => List.unmodifiable(_items.values);

  List<Expense> _activeSorted() {
    final active = _items.values.where((item) => !item.isDeleted).toList()
      ..sort((a, b) {
        final dateCompare = b.expenseDate.compareTo(a.expenseDate);
        if (dateCompare != 0) {
          return dateCompare;
        }
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return List.unmodifiable(active);
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_activeSorted());
    }
  }

  @override
  Stream<List<Expense>> watchExpenses() {
    // Emit current snapshot immediately on subscribe, then all subsequent updates.
    return Stream<List<Expense>>.multi((multi) {
      multi.add(_activeSorted());
      final subscription = _controller.stream.listen(
        multi.add,
        onError: multi.addError,
        onDone: multi.close,
      );
      multi.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> addExpense(Expense expense) async {
    _items[expense.id] = expense.copyWith(
      syncStatus: SyncStatus.pending,
      isDeleted: false,
    );
    _emit();
  }

  @override
  Future<void> updateExpense(Expense expense) async {
    if (!_items.containsKey(expense.id)) {
      throw StateError('Cannot update missing expense: ${expense.id}');
    }
    _items[expense.id] = expense.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    _emit();
  }

  @override
  Future<void> softDeleteExpense(String id) async {
    final existing = _items[id];
    if (existing == null) {
      return;
    }
    _items[id] = existing.copyWith(
      isDeleted: true,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}
