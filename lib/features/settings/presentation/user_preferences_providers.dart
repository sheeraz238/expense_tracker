import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_logger.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/domain/quick_add_parser.dart';
import '../data/user_preferences_store.dart';
import '../domain/user_preferences.dart';
import '../domain/user_preferences_store.dart';

/// Injectable preference store; defaults to a `shared_preferences` backend.
final userPreferencesStoreProvider = Provider<UserPreferencesStore>(
  (ref) => SharedPreferencesUserPreferencesStore(),
);

/// Persisted budget and base currency preferences.
final userPreferencesProvider =
    AsyncNotifierProvider<UserPreferencesController, UserPreferences>(
      UserPreferencesController.new,
    );

/// Outcome of saving the monthly budget from raw text input.
class BudgetUpdateResult {
  const BudgetUpdateResult._({
    required this.isSaved,
    this.amountMinor,
    this.errorMessage,
  });

  const BudgetUpdateResult.saved(int amountMinor)
    : this._(isSaved: true, amountMinor: amountMinor);

  const BudgetUpdateResult.invalid(String message)
    : this._(isSaved: false, errorMessage: message);

  const BudgetUpdateResult.persistenceFailed()
    : this._(
        isSaved: false,
        errorMessage: 'Could not save monthly budget. Please try again.',
      );

  final bool isSaved;
  final int? amountMinor;
  final String? errorMessage;
}

class UserPreferencesController extends AsyncNotifier<UserPreferences> {
  @override
  Future<UserPreferences> build() async {
    try {
      return await ref.watch(userPreferencesStoreProvider).load();
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical(
        'User preferences load failed',
        error,
        stackTrace,
      );
      return UserPreferences.defaults;
    }
  }

  UserPreferences get _current => state.value ?? UserPreferences.defaults;

  /// Persists a new base currency immediately and reverts if the write fails.
  Future<bool> setBaseCurrency(CurrencyCode code) async {
    final previous = _current;
    if (previous.baseCurrency == code) {
      state = AsyncData(previous);
      return true;
    }

    state = AsyncData(previous.copyWith(baseCurrency: code));
    try {
      await ref.read(userPreferencesStoreProvider).saveBaseCurrency(code);
      return true;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical(
        'Saving base currency failed',
        error,
        stackTrace,
      );
      state = AsyncData(previous);
      return false;
    }
  }

  /// Persists [amountMinor] as the monthly budget, reverting on write failure.
  Future<bool> setMonthlyBudgetMinor(int amountMinor) async {
    if (amountMinor <= 0) {
      return false;
    }

    final previous = _current;
    state = AsyncData(previous.copyWith(monthlyBudgetMinor: amountMinor));
    try {
      await ref
          .read(userPreferencesStoreProvider)
          .saveMonthlyBudgetMinor(amountMinor);
      return true;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical(
        'Saving monthly budget failed',
        error,
        stackTrace,
      );
      state = AsyncData(previous);
      return false;
    }
  }

  /// Parses [raw] with [QuickAddParser.parseAmountMinor] (strict integer
  /// minor-unit math) and persists the resulting budget.
  Future<BudgetUpdateResult> updateMonthlyBudgetFromText(String raw) async {
    final parsed = QuickAddParser.parseAmountMinor(raw);
    final amountMinor = parsed.amountMinor;
    if (amountMinor == null) {
      return BudgetUpdateResult.invalid(
        parsed.error ?? 'Enter a valid monthly budget.',
      );
    }

    final saved = await setMonthlyBudgetMinor(amountMinor);
    return saved
        ? BudgetUpdateResult.saved(amountMinor)
        : const BudgetUpdateResult.persistenceFailed();
  }
}
