import '../../expenses/domain/expense_enums.dart';
import 'user_preferences.dart';

/// Persists local user preferences for budget and base currency.
///
/// Pure Dart only; implementations live in the data layer.
abstract interface class UserPreferencesStore {
  /// Loads saved preferences, returning defaults when nothing is stored.
  Future<UserPreferences> load();

  /// Persists the selected base [code].
  Future<void> saveBaseCurrency(CurrencyCode code);

  /// Persists the monthly budget in integer minor units.
  Future<void> saveMonthlyBudgetMinor(int amountMinor);
}
