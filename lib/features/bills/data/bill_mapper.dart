import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../expenses/domain/expense_enums.dart';
import '../domain/recurring_bill.dart';

/// Maps between Drift SQLite rows/companions and pure Dart [RecurringBill].
abstract final class BillMapper {
  static RecurringBill toDomain(RecurringBillRow row) {
    return RecurringBill(
      id: row.id,
      title: row.title,
      amountMinor: row.amountMinor,
      currency: _parseCurrency(row.currencyCode),
      category: _parseCategory(row.category),
      dueDayOfMonth: row.dueDayOfMonth,
      isActive: row.isActive,
      isDeleted: row.isDeleted,
      updatedAt: row.updatedAt.toUtc(),
      syncStatus: _parseSyncStatus(row.syncStatus),
      retryCount: row.retryCount,
    );
  }

  static RecurringBillsCompanion toCompanion(
    RecurringBill bill, {
    required DateTime updatedAtUtc,
    required SyncStatus syncStatus,
  }) {
    if (bill.dueDayOfMonth < 1 || bill.dueDayOfMonth > 31) {
      throw ArgumentError.value(
        bill.dueDayOfMonth,
        'dueDayOfMonth',
        'Must be between 1 and 31',
      );
    }

    return RecurringBillsCompanion.insert(
      id: bill.id,
      title: bill.title,
      amountMinor: bill.amountMinor,
      currencyCode: bill.currency.code,
      category: bill.category.name,
      dueDayOfMonth: bill.dueDayOfMonth,
      isActive: Value(bill.isActive),
      isDeleted: Value(bill.isDeleted),
      updatedAt: updatedAtUtc.toUtc(),
      syncStatus: Value(syncStatus.name),
      retryCount: Value(bill.retryCount),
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
