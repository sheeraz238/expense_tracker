import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../currency/presentation/currency_providers.dart';
import '../../settings/domain/user_preferences.dart';
import '../../settings/presentation/auth_providers.dart';
import '../../settings/presentation/user_preferences_providers.dart';
import '../data/expense_repository_impl.dart';
import '../data/receipt_storage_service.dart';
import '../domain/budget.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';
import '../domain/expense_repository.dart';
import '../domain/quick_add_parser.dart';
import '../domain/safe_to_spend_calculator.dart';
import 'sync_providers.dart';

export '../../../core/database/database_providers.dart'
    show
        appDatabaseProvider,
        expenseDaoProvider,
        failedSyncCountProvider,
        pendingSyncCountProvider,
        unsyncedSyncCountProvider,
        uuidProvider;

final quickAddParserProvider = Provider<QuickAddParser>(
  (ref) => const QuickAddParser(),
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepositoryImpl(ref.watch(expenseDaoProvider)),
);

/// Receipt vault used by Quick Add to compress and store receipt photos.
final receiptStorageProvider = Provider<ReceiptStorage>(
  (ref) => ReceiptStorageService(),
);

final expensesStreamProvider = StreamProvider<List<Expense>>((ref) {
  final repository = ref.watch(expenseRepositoryProvider);
  return repository.watchExpenses();
});

/// Monthly budget driven by persisted user preferences and base currency.
final monthlyBudgetProvider = Provider<Budget>((ref) {
  final preferences =
      ref.watch(userPreferencesProvider).value ?? UserPreferences.defaults;
  final now = DateTime.now();
  final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
  return Budget(
    id: 'local-monthly-budget',
    monthKey: monthKey,
    limitMinor: preferences.monthlyBudgetMinor,
    currency: preferences.baseCurrency,
  );
});

/// Real Safe-to-Spend Today summary computed with [SafeToSpendCalculator].
final safeToSpendProvider = Provider<SafeToSpendSummary>((ref) {
  final budget = ref.watch(monthlyBudgetProvider);
  final expenses = ref.watch(expensesStreamProvider).value ?? const <Expense>[];
  final rates = ref.watch(exchangeRatesProvider).value;
  return SafeToSpendCalculator.calculate(
    budget: budget,
    expenses: expenses,
    now: DateTime.now(),
    rates: rates,
  );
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
    required String? receiptLocalPath,
    required DateTime? warrantyExpiresAt,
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
        receiptLocalPath: receiptLocalPath,
        warrantyExpiresAt: warrantyExpiresAt,
        updatedAt: nowUtc,
        syncStatus: SyncStatus.pending,
      );
      await repository.addExpense(expense);
    });

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  Future<bool> updateExpense(
    Expense existing, {
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,
    required DateTime expenseDate,
    required String? receiptLocalPath,
    required DateTime? warrantyExpiresAt,
  }) async {
    state = const AsyncLoading();
    final repository = ref.read(expenseRepositoryProvider);

    final result = await AsyncValue.guard(() async {
      final receiptChanged = receiptLocalPath != existing.receiptLocalPath;
      final updated = existing.copyWith(
        title: title.trim(),
        amountMinor: amountMinor,
        currency: currency,
        category: category,
        expenseDate: expenseDate,
        receiptLocalPath: receiptLocalPath,
        // A changed or removed local receipt invalidates any previously
        // uploaded remote image so Phase 6 sync uploads the new file.
        receiptRemotePath: receiptChanged ? null : existing.receiptRemotePath,
        warrantyExpiresAt: warrantyExpiresAt,
        updatedAt: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      );
      await repository.updateExpense(updated);
    });

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  Future<bool> softDeleteExpense(String id) async {
    state = const AsyncLoading();
    final repository = ref.read(expenseRepositoryProvider);

    final result = await AsyncValue.guard(
      () => repository.softDeleteExpense(id),
    );

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  void _triggerOpportunisticSync() {
    if (!ref.read(isSupabaseConfiguredProvider)) {
      return;
    }
    if (ref.read(authRepositoryProvider).currentUser == null) {
      return;
    }
    ref.read(syncControllerProvider.notifier).triggerOpportunisticSync();
  }
}
