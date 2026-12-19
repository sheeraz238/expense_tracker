import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/expense_dao.dart';
import '../data/expense_repository_impl.dart';
import '../domain/budget.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import '../domain/expense_repository.dart';
import '../domain/quick_add_parser.dart';

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final quickAddParserProvider = Provider<QuickAddParser>(
  (ref) => const QuickAddParser(),
);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final expenseDaoProvider = Provider<ExpenseDao>(
  (ref) => ref.watch(appDatabaseProvider).expenseDao,
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepositoryImpl(ref.watch(expenseDaoProvider)),
);

final expensesStreamProvider = StreamProvider<List<Expense>>((ref) {
  final repository = ref.watch(expenseRepositoryProvider);
  return repository.watchExpenses();
});

final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(expenseDaoProvider).watchPendingSyncCount();
});

/// Mock monthly budget placeholder until Phase 4 currency conversion & settings.
final monthlyBudgetProvider = Provider<Budget>((ref) {
  final now = DateTime.now();
  final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  return Budget(
    id: 'mock-monthly-budget',
    monthKey: monthKey,
    limitMinor: 150000, // $1,500.00 placeholder
    currency: CurrencyCode.USD,
  );
});

/// Simple same-currency placeholder for Safe-to-Spend Today.
///
/// Full multi-currency conversion and edge-case engine arrive in Phase 4.
final safeToSpendPlaceholderMinorProvider = Provider<int>((ref) {
  final budget = ref.watch(monthlyBudgetProvider);
  final expenses = ref.watch(expensesStreamProvider).value ?? const <Expense>[];
  final now = DateTime.now();

  final spentMinor = expenses
      .where(
        (expense) =>
            !expense.isDeleted &&
            expense.currency == budget.currency &&
            expense.expenseDate.year == now.year &&
            expense.expenseDate.month == now.month,
      )
      .fold<int>(0, (sum, expense) => sum + expense.amountMinor);

  final remainingMinor = budget.limitMinor - spentMinor;
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  final remainingDays = (daysInMonth - now.day + 1).clamp(1, daysInMonth);
  return remainingMinor ~/ remainingDays;
});

final expensesControllerProvider =
    NotifierProvider<ExpensesController, AsyncValue<void>>(
      ExpensesController.new,
    );

class ExpensesController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> addExpense({
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,
    required DateTime expenseDate,
  }) async {
    state = const AsyncLoading();
    final repository = ref.read(expenseRepositoryProvider);
    final uuid = ref.read(uuidProvider);

    final result = await AsyncValue.guard(() async {
      final nowUtc = DateTime.now().toUtc();
      final expense = Expense(
        id: uuid.v4(),
        title: title.trim(),
        amountMinor: amountMinor,
        currency: currency,
        category: category,
        expenseDate: expenseDate,
        updatedAt: nowUtc,
        syncStatus: SyncStatus.pending,
      );
      await repository.addExpense(expense);
    });

    state = result;
    return !result.hasError;
  }

  Future<bool> updateExpense(
    Expense existing, {
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,
    required DateTime expenseDate,
  }) async {
    state = const AsyncLoading();
    final repository = ref.read(expenseRepositoryProvider);

    final result = await AsyncValue.guard(() async {
      final updated = existing.copyWith(
        title: title.trim(),
        amountMinor: amountMinor,
        currency: currency,
        category: category,
        expenseDate: expenseDate,
        updatedAt: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      );
      await repository.updateExpense(updated);
    });

    state = result;
    return !result.hasError;
  }

  Future<bool> softDeleteExpense(String id) async {
    state = const AsyncLoading();
    final repository = ref.read(expenseRepositoryProvider);

    final result = await AsyncValue.guard(
      () => repository.softDeleteExpense(id),
    );

    state = result;
    return !result.hasError;
  }
}
