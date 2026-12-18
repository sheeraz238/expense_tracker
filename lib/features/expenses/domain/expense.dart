import 'package:freezed_annotation/freezed_annotation.dart';

import 'expense_enums.dart';

part 'expense.freezed.dart';
part 'expense.g.dart';

/// Core immutable expense entity.
///
/// Monetary amounts are always stored as positive integer minor units
/// (`amountMinor`, e.g., `$12.50 = 1250`). Pure Dart only.
@freezed
abstract class Expense with _$Expense {
  const factory Expense({
    required String id,
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,
    required DateTime expenseDate,
    String? receiptLocalPath,
    String? receiptRemotePath,
    DateTime? warrantyExpiresAt,
    @Default(false) bool isDeleted,
    required DateTime updatedAt,
    @Default(SyncStatus.pending) SyncStatus syncStatus,
    @Default(0) int retryCount,
  }) = _Expense;

  factory Expense.fromJson(Map<String, dynamic> json) =>
      _$ExpenseFromJson(json);
}
