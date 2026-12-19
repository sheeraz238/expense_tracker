import 'package:expense_tracker/features/expenses/data/in_memory_expense_repository.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/presentation/expense_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late InMemoryExpenseRepository repository;
  late ProviderContainer container;

  Expense buildExpense({String? receiptLocalPath, String? receiptRemotePath}) {
    final timestamp = DateTime.utc(2026, 12, 18, 10, 30);
    return Expense(
      id: 'exp-1',
      title: 'Headphones',
      amountMinor: 9900,
      currency: CurrencyCode.USD,
      category: ExpenseCategory.shopping,
      expenseDate: timestamp,
      receiptLocalPath: receiptLocalPath,
      receiptRemotePath: receiptRemotePath,
      updatedAt: timestamp,
      syncStatus: SyncStatus.synced,
    );
  }

  Future<InMemoryExpenseRepository> createContainer(
    Expense initialExpense,
  ) async {
    repository = InMemoryExpenseRepository(initialExpenses: [initialExpense]);
    container = ProviderContainer(
      overrides: [expenseRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(() {
      container.dispose();
      repository.dispose();
    });
    return repository;
  }

  test(
    'updateExpense clearing receipt persists null local path and resets remote',
    () async {
      final initial = buildExpense(
        receiptLocalPath: '/receipts/old.jpg',
        receiptRemotePath: 'user-1/exp-1.jpg',
      );
      await createContainer(initial);

      final success = await container
          .read(expensesControllerProvider.notifier)
          .updateExpense(
            initial,
            title: initial.title,
            amountMinor: initial.amountMinor,
            currency: initial.currency,
            category: initial.category,
            expenseDate: initial.expenseDate,
            receiptLocalPath: null,
            warrantyExpiresAt: null,
          );

      expect(success, isTrue);
      final stored = repository.allRecords.single;
      expect(stored.receiptLocalPath, isNull);
      expect(stored.receiptRemotePath, isNull);
      expect(stored.syncStatus, SyncStatus.pending);
    },
  );

  test('updateExpense changing receipt resets stale remote path', () async {
    final initial = buildExpense(
      receiptLocalPath: '/receipts/old.jpg',
      receiptRemotePath: 'user-1/exp-1.jpg',
    );
    await createContainer(initial);

    final success = await container
        .read(expensesControllerProvider.notifier)
        .updateExpense(
          initial,
          title: 'Headphones',
          amountMinor: 9900,
          currency: CurrencyCode.USD,
          category: ExpenseCategory.shopping,
          expenseDate: initial.expenseDate,
          receiptLocalPath: '/receipts/new.jpg',
          warrantyExpiresAt: DateTime(2028, 1, 1),
        );

    expect(success, isTrue);
    final stored = repository.allRecords.single;
    expect(stored.receiptLocalPath, '/receipts/new.jpg');
    expect(stored.receiptRemotePath, isNull);
    expect(stored.warrantyExpiresAt, DateTime(2028, 1, 1));
  });

  test('updateExpense keeping same receipt preserves remote path', () async {
    final initial = buildExpense(
      receiptLocalPath: '/receipts/same.jpg',
      receiptRemotePath: 'user-1/exp-1.jpg',
    );
    await createContainer(initial);

    final success = await container
        .read(expensesControllerProvider.notifier)
        .updateExpense(
          initial,
          title: 'Renamed',
          amountMinor: 9900,
          currency: CurrencyCode.USD,
          category: ExpenseCategory.shopping,
          expenseDate: initial.expenseDate,
          receiptLocalPath: '/receipts/same.jpg',
          warrantyExpiresAt: null,
        );

    expect(success, isTrue);
    final stored = repository.allRecords.single;
    expect(stored.title, 'Renamed');
    expect(stored.receiptLocalPath, '/receipts/same.jpg');
    expect(stored.receiptRemotePath, 'user-1/exp-1.jpg');
  });
}
