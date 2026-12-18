import 'package:freezed_annotation/freezed_annotation.dart';

import 'expense_enums.dart';

part 'budget.freezed.dart';
part 'budget.g.dart';

/// Monthly budget entity storing limits in integer minor units.
///
/// Pure Dart only.
@freezed
abstract class Budget with _$Budget {
  const factory Budget({
    required String id,
    required String monthKey,
    required int limitMinor,
    required CurrencyCode currency,
  }) = _Budget;

  factory Budget.fromJson(Map<String, dynamic> json) => _$BudgetFromJson(json);
}
