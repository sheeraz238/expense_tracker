import 'package:freezed_annotation/freezed_annotation.dart';

import '../../expenses/domain/expense_enums.dart';

part 'recurring_bill.freezed.dart';
part 'recurring_bill.g.dart';

/// A recurring monthly bill such as rent, internet, or a subscription.
///
/// Monetary amounts are stored as positive integer minor units (`amountMinor`).
/// Pure Dart only — never import Flutter, Drift, Dio, or Supabase here.
@freezed
abstract class RecurringBill with _$RecurringBill {
  const factory RecurringBill({
    required String id,
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,

    /// Preferred day of the month the bill is due (`1..31`).
    ///
    /// Months with fewer days safely clamp to their last day via
    /// `BillScheduleHelper`.
    required int dueDayOfMonth,
    @Default(true) bool isActive,
    @Default(false) bool isDeleted,
    required DateTime updatedAt,
    @Default(SyncStatus.pending) SyncStatus syncStatus,
    @Default(0) int retryCount,
  }) = _RecurringBill;

  factory RecurringBill.fromJson(Map<String, dynamic> json) =>
      _$RecurringBillFromJson(json);
}
