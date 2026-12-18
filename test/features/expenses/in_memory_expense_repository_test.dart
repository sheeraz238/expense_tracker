import 'package:expense_tracker/features/expenses/data/in_memory_expense_repository.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Expense buildExpense({
    required String id,
    String title = 'Chai',
    int amountMinor = 25000,
    CurrencyCode currency = CurrencyCode.PKR,
    DateTime? expenseDate,
  }) {
    final now = DateTime.utc(2026, 12, 18);
    return Expense(
      id: id,
      title: title,
      amountMinor: amountMinor,
      currency: currency,
      category: ExpenseCategory.food,
      expenseDate: expenseDate ?? now,
      updatedAt: now,
    );
  }

  test('emits active expenses and hides soft-deleted rows', () async {
    final repo = InMemoryExpenseRepository();
    addTearDown(repo.dispose);

    final emissions = <List<Expense>>[];
    final sub = repo.watchExpenses().listen(emissions.add);
    addTearDown(sub.cancel);

    await pumpEventQueue();
    expect(emissions.last, isEmpty);

    final first = buildExpense(id: '1', title: 'Chai');
    await repo.addExpense(first);
    await pumpEventQueue();
    expect(emissions.last.map((e) => e.id), ['1']);

    await repo.updateExpense(first.copyWith(title: 'Green Tea'));
    await pumpEventQueue();
    expect(emissions.last.single.title, 'Green Tea');
    expect(emissions.last.single.syncStatus, SyncStatus.pending);

    await repo.softDeleteExpense('1');
    await pumpEventQueue();
    expect(emissions.last, isEmpty);

    // Soft-deleted row stays stored for future sync.
    expect(repo.allRecords.single.isDeleted, isTrue);
    expect(repo.allRecords.single.syncStatus, SyncStatus.pending);
  });
}
