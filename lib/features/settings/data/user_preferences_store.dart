import 'package:shared_preferences/shared_preferences.dart';

import '../../expenses/domain/expense_enums.dart';
import '../domain/user_preferences.dart';
import '../domain/user_preferences_store.dart';

/// [UserPreferencesStore] backed by `shared_preferences`.
///
/// Corrupt, unknown, or non-positive stored values fall back cleanly to
/// [UserPreferences.defaults].
class SharedPreferencesUserPreferencesStore implements UserPreferencesStore {
  static const String baseCurrencyKey = 'prefs.base_currency';
  static const String monthlyBudgetKey = 'prefs.monthly_budget_minor';

  @override
  Future<UserPreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    final storedCurrency = _parseCurrency(prefs.getString(baseCurrencyKey));
    final storedBudget = prefs.getInt(monthlyBudgetKey);
    final validBudget = storedBudget != null && storedBudget > 0
        ? storedBudget
        : UserPreferences.defaultMonthlyBudgetMinor;

    return UserPreferences(
      baseCurrency: storedCurrency ?? UserPreferences.defaultBaseCurrency,
      monthlyBudgetMinor: validBudget,
    );
  }

  @override
  Future<void> saveBaseCurrency(CurrencyCode code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(baseCurrencyKey, code.code);
  }

  @override
  Future<void> saveMonthlyBudgetMinor(int amountMinor) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(monthlyBudgetKey, amountMinor);
  }

  static CurrencyCode? _parseCurrency(String? raw) {
    if (raw == null) {
      return null;
    }
    for (final code in CurrencyCode.values) {
      if (code.code == raw) {
        return code;
      }
    }
    return null;
  }
}

/// Deterministic in-memory preference store for tests and offline stubs.
class InMemoryUserPreferencesStore implements UserPreferencesStore {
  InMemoryUserPreferencesStore({
    UserPreferences initial = UserPreferences.defaults,
    this.failWrites = false,
  }) : _preferences = initial;

  UserPreferences _preferences;
  bool failWrites;

  UserPreferences get current => _preferences;

  @override
  Future<UserPreferences> load() async => _preferences;

  @override
  Future<void> saveBaseCurrency(CurrencyCode code) async {
    if (failWrites) {
      throw StateError('Simulated preference write failure');
    }
    _preferences = _preferences.copyWith(baseCurrency: code);
  }

  @override
  Future<void> saveMonthlyBudgetMinor(int amountMinor) async {
    if (failWrites) {
      throw StateError('Simulated preference write failure');
    }
    _preferences = _preferences.copyWith(monthlyBudgetMinor: amountMinor);
  }
}
