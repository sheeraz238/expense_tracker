import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/expense.dart';
import '../domain/expense_enums.dart';

/// Maps between Drift SQLite rows/companions and pure Dart [Expense] entities.
abstract final class ExpenseMapper {
  static Expense toDomain(ExpenseRow row) {
    return Expense(
      id: row.id,
      title: row.title,
      amountMinor: row.amountMinor,
      currency: _parseCurrency(row.currencyCode),
      category: _parseCategory(row.category),
      expenseDate: row.expenseDate.toUtc(),
      receiptLocalPath: row.receiptLocalPath,
      receiptRemotePath: row.receiptRemotePath,
      warrantyExpiresAt: row.warrantyExpiresAt?.toUtc(),
      isDeleted: row.isDeleted,
      updatedAt: row.updatedAt.toUtc(),
      syncStatus: _parseSyncStatus(row.syncStatus),
      retryCount: row.retryCount,
    );
  }

  static ExpensesCompanion toCompanion(
    Expense expense, {
    required DateTime updatedAtUtc,
    required SyncStatus syncStatus,
    bool? isDeletedOverride,
  }) {
    return ExpensesCompanion.insert(
      id: expense.id,
      title: expense.title,
      amountMinor: expense.amountMinor,
      currencyCode: expense.currency.code,
      category: expense.category.name,
      expenseDate: expense.expenseDate.toUtc(),
      receiptLocalPath: Value(expense.receiptLocalPath),
      receiptRemotePath: Value(expense.receiptRemotePath),
      warrantyExpiresAt: Value(expense.warrantyExpiresAt?.toUtc()),
      isDeleted: Value(isDeletedOverride ?? expense.isDeleted),
      updatedAt: updatedAtUtc.toUtc(),
      syncStatus: syncStatus.name,
      retryCount: Value(expense.retryCount),
    );
  }

  static CurrencyCode _parseCurrency(String raw) {
    return CurrencyCode.values.firstWhere(
      (code) => code.code == raw,
      orElse: () => throw FormatException('Unknown currency code: $raw'),
    );
  }

  static ExpenseCategory _parseCategory(String raw) {
    return ExpenseCategory.values.firstWhere(
      (cat) => cat.name == raw,
      orElse: () => ExpenseCategory.other,
    );
  }

  static SyncStatus _parseSyncStatus(String raw) {
    return SyncStatus.values.firstWhere(
      (status) => status.name == raw,
      orElse: () => SyncStatus.pending,
    );
  }
}
