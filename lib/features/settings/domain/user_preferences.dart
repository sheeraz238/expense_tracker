import '../../expenses/domain/expense_enums.dart';

/// Persisted user preferences for the monthly budget and base currency.
///
/// Pure Dart only.
class UserPreferences {
  const UserPreferences({
    required this.baseCurrency,
    required this.monthlyBudgetMinor,
  });

  /// Default monthly budget in minor units (`1,500.00`).
  static const int defaultMonthlyBudgetMinor = 150000;

  /// Default base currency used when nothing has been saved yet.
  static const CurrencyCode defaultBaseCurrency = CurrencyCode.USD;

  static const UserPreferences defaults = UserPreferences(
    baseCurrency: defaultBaseCurrency,
    monthlyBudgetMinor: defaultMonthlyBudgetMinor,
  );

  final CurrencyCode baseCurrency;
  final int monthlyBudgetMinor;

  UserPreferences copyWith({
    CurrencyCode? baseCurrency,
    int? monthlyBudgetMinor,
  }) {
    return UserPreferences(
      baseCurrency: baseCurrency ?? this.baseCurrency,
      monthlyBudgetMinor: monthlyBudgetMinor ?? this.monthlyBudgetMinor,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is UserPreferences &&
            other.baseCurrency == baseCurrency &&
            other.monthlyBudgetMinor == monthlyBudgetMinor;
  }

  @override
  int get hashCode => Object.hash(baseCurrency, monthlyBudgetMinor);

  @override
  String toString() =>
      'UserPreferences(baseCurrency: $baseCurrency, '
      'monthlyBudgetMinor: $monthlyBudgetMinor)';
}
