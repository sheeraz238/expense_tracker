import 'dart:async';

import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/core/database/database_providers.dart';
import 'package:expense_tracker/features/bills/data/bill_mapper.dart';
import 'package:expense_tracker/features/bills/domain/recurring_bill.dart';
import 'package:expense_tracker/features/expenses/data/expense_mapper.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense(String id, SyncStatus status) {
  return Expense(
    id: id,
    title: 'Expense $id',
    amountMinor: 1000,
    currency: CurrencyCode.USD,
    category: ExpenseCategory.food,
    expenseDate: DateTime.utc(2026, 12, 18),
    updatedAt: DateTime.utc(2026, 12, 19),
    syncStatus: status,
  );
}

RecurringBill _bill(String id, SyncStatus status) {
  return RecurringBill(
    id: id,
    title: 'Bill $id',
    amountMinor: 5000,
    currency: CurrencyCode.USD,
    category: ExpenseCategory.bills,
    dueDayOfMonth: 15,
    updatedAt: DateTime.utc(2026, 12, 19),
    syncStatus: status,
  );
}

Future<int> _firstCount(
  ProviderContainer container,
  StreamProvider<int> provider,
) {
  final completer = Completer<int>();
  final subscription = container.listen<AsyncValue<int>>(provider, (
    previous,
    next,
  ) {
    final value = next.value;
    if (value != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }, fireImmediately: true);
  return completer.future.whenComplete(subscription.close);
}

void main() {
  test(
    'unsynced and failed counts combine expenses and recurring bills',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await db.expenseDao.upsertExpense(
        ExpenseMapper.toCompanion(
          _expense('exp-pending', SyncStatus.pending),
          updatedAtUtc: DateTime.utc(2026, 12, 19),
          syncStatus: SyncStatus.pending,
        ),
      );
      await db.expenseDao.upsertExpense(
        ExpenseMapper.toCompanion(
          _expense('exp-failed', SyncStatus.failed),
          updatedAtUtc: DateTime.utc(2026, 12, 19),
          syncStatus: SyncStatus.failed,
        ),
      );
      await db.billDao.upsertBill(
        BillMapper.toCompanion(
          _bill('bill-pending', SyncStatus.pending),
          updatedAtUtc: DateTime.utc(2026, 12, 19),
          syncStatus: SyncStatus.pending,
        ),
      );
      await db.billDao.upsertBill(
        BillMapper.toCompanion(
          _bill('bill-failed', SyncStatus.failed),
          updatedAtUtc: DateTime.utc(2026, 12, 19),
          syncStatus: SyncStatus.failed,
        ),
      );

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      expect(await _firstCount(container, unsyncedSyncCountProvider), 4);
      expect(await _firstCount(container, failedSyncCountProvider), 2);
    },
  );
}
