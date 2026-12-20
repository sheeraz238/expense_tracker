import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/settings/data/user_preferences_store.dart';
import 'package:expense_tracker/features/settings/domain/user_preferences.dart';
import 'package:expense_tracker/features/settings/presentation/user_preferences_providers.dart';
import 'package:expense_tracker/features/currency/presentation/currency_providers.dart';
import 'package:expense_tracker/features/expenses/presentation/expense_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SharedPreferencesUserPreferencesStore', () {
    test('loads defaults when nothing is saved and persists updates', () async {
      SharedPreferences.setMockInitialValues({});
      final store = SharedPreferencesUserPreferencesStore();

      final defaults = await store.load();
      expect(defaults, UserPreferences.defaults);
      expect(defaults.baseCurrency, CurrencyCode.USD);
      expect(defaults.monthlyBudgetMinor, 150000);

      await store.saveBaseCurrency(CurrencyCode.EUR);
      await store.saveMonthlyBudgetMinor(225050);

      final reloaded = await store.load();
      expect(reloaded.baseCurrency, CurrencyCode.EUR);
      expect(reloaded.monthlyBudgetMinor, 225050);
    });

    test('falls back to defaults for corrupt stored values', () async {
      SharedPreferences.setMockInitialValues({
        SharedPreferencesUserPreferencesStore.baseCurrencyKey: 'JPY',
        SharedPreferencesUserPreferencesStore.monthlyBudgetKey: -500,
      });
      final store = SharedPreferencesUserPreferencesStore();

      final loaded = await store.load();
      expect(loaded, UserPreferences.defaults);
    });

    test('InMemoryUserPreferencesStore persists values in memory', () async {
      final store = InMemoryUserPreferencesStore();
      await store.saveBaseCurrency(CurrencyCode.GBP);
      await store.saveMonthlyBudgetMinor(8800);

      expect(store.current.baseCurrency, CurrencyCode.GBP);
      expect(store.current.monthlyBudgetMinor, 8800);
      expect((await store.load()).baseCurrency, CurrencyCode.GBP);
    });
  });

  group('UserPreferences providers', () {
    test(
      'baseCurrency and monthlyBudget react to preference updates',
      () async {
        final store = InMemoryUserPreferencesStore();
        final container = ProviderContainer(
          overrides: [userPreferencesStoreProvider.overrideWithValue(store)],
        );
        addTearDown(container.dispose);

        await container.read(userPreferencesProvider.future);
        expect(container.read(baseCurrencyProvider), CurrencyCode.USD);
        expect(
          container.read(monthlyBudgetProvider).currency,
          CurrencyCode.USD,
        );
        expect(container.read(monthlyBudgetProvider).limitMinor, 150000);

        final budgetResult = await container
            .read(userPreferencesProvider.notifier)
            .updateMonthlyBudgetFromText('2,345.67');
        expect(budgetResult.isSaved, isTrue);
        expect(budgetResult.amountMinor, 234567);
        expect(store.current.monthlyBudgetMinor, 234567);
        expect(container.read(monthlyBudgetProvider).limitMinor, 234567);

        final currencySaved = await container
            .read(userPreferencesProvider.notifier)
            .setBaseCurrency(CurrencyCode.EUR);
        expect(currencySaved, isTrue);
        expect(store.current.baseCurrency, CurrencyCode.EUR);
        expect(container.read(baseCurrencyProvider), CurrencyCode.EUR);
        expect(
          container.read(monthlyBudgetProvider).currency,
          CurrencyCode.EUR,
        );
        // Currency changes never auto-convert the saved budget figure.
        expect(container.read(monthlyBudgetProvider).limitMinor, 234567);
      },
    );

    test('parses valid budget text with integer minor-unit math', () async {
      final store = InMemoryUserPreferencesStore();
      final container = ProviderContainer(
        overrides: [userPreferencesStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      await container.read(userPreferencesProvider.future);

      final result = await container
          .read(userPreferencesProvider.notifier)
          .updateMonthlyBudgetFromText('1500.5');

      expect(result.isSaved, isTrue);
      expect(result.amountMinor, 150050);
      expect(store.current.monthlyBudgetMinor, 150050);
    });

    test(
      'rejects invalid budget text without changing saved preferences',
      () async {
        final store = InMemoryUserPreferencesStore(
          initial: const UserPreferences(
            baseCurrency: CurrencyCode.USD,
            monthlyBudgetMinor: 150000,
          ),
        );
        final container = ProviderContainer(
          overrides: [userPreferencesStoreProvider.overrideWithValue(store)],
        );
        addTearDown(container.dispose);
        await container.read(userPreferencesProvider.future);

        final invalidInputs = <String, String>{
          '': 'Enter an amount.',
          'abc': 'Enter a valid amount.',
          '0': 'Amount must be greater than zero.',
          '-5': 'Amount must be greater than zero.',
          '12.345': 'Use at most 2 decimal places.',
          '1000000000': 'Amount exceeds supported maximum.',
        };

        for (final entry in invalidInputs.entries) {
          final result = await container
              .read(userPreferencesProvider.notifier)
              .updateMonthlyBudgetFromText(entry.key);
          expect(result.isSaved, isFalse, reason: 'input "${entry.key}"');
          expect(result.errorMessage, entry.value);
        }

        expect(store.current.monthlyBudgetMinor, 150000);
        expect(container.read(monthlyBudgetProvider).limitMinor, 150000);
      },
    );

    test('reverts optimistic updates when the store write fails', () async {
      final store = InMemoryUserPreferencesStore(failWrites: true);
      final container = ProviderContainer(
        overrides: [userPreferencesStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      await container.read(userPreferencesProvider.future);

      final currencySaved = await container
          .read(userPreferencesProvider.notifier)
          .setBaseCurrency(CurrencyCode.PKR);
      expect(currencySaved, isFalse);
      expect(container.read(baseCurrencyProvider), CurrencyCode.USD);

      final budgetResult = await container
          .read(userPreferencesProvider.notifier)
          .updateMonthlyBudgetFromText('2500');
      expect(budgetResult.isSaved, isFalse);
      expect(budgetResult.errorMessage, contains('Could not save'));
      expect(container.read(monthlyBudgetProvider).limitMinor, 150000);
      expect(store.current, UserPreferences.defaults);
    });
  });
}
