import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/core/network/connectivity_providers.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/currency/presentation/currency_providers.dart';
import 'package:expense_tracker/features/expenses/data/sync_cursor_store.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/presentation/expense_providers.dart';
import 'package:expense_tracker/features/expenses/presentation/sync_providers.dart';
import 'package:expense_tracker/features/settings/data/user_preferences_store.dart';
import 'package:expense_tracker/features/settings/domain/auth_repository.dart';
import 'package:expense_tracker/features/settings/presentation/auth_providers.dart';
import 'package:expense_tracker/features/settings/presentation/user_preferences_providers.dart';
import 'package:expense_tracker/features/settings/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

class _StreamErrorAuthRepository implements AuthRepository {
  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> get authStateChanges => Stream<AuthUser?>.error(
    const PostgrestException(
      message: 'permission denied for table expenses',
      code: '42501',
    ),
  );

  @override
  Future<AuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailPassword({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildSettings({
    required InMemoryUserPreferencesStore prefsStore,
    bool configured = false,
    AuthRepository? authRepository,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        userPreferencesStoreProvider.overrideWithValue(prefsStore),
        isSupabaseConfiguredProvider.overrideWithValue(configured),
        authRepositoryProvider.overrideWithValue(
          authRepository ?? const UnconfiguredAuthRepository(),
        ),
        connectivityOnlineProvider.overrideWith(
          (ref) => Stream<bool>.value(true),
        ),
        syncCursorStoreProvider.overrideWithValue(InMemorySyncCursorStore()),
        unsyncedSyncCountProvider.overrideWith((ref) => Stream<int>.value(0)),
        failedSyncCountProvider.overrideWith((ref) => Stream<int>.value(0)),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
    );
  }

  testWidgets(
    'saves valid budget text as integer minor units with inline confirmation',
    (tester) async {
      final store = InMemoryUserPreferencesStore();

      await tester.pumpWidget(buildSettings(prefsStore: store));
      await tester.pumpAndSettle();

      expect(find.text('Budget & Currency'), findsOneWidget);
      expect(find.text('Monthly budget (USD)'), findsOneWidget);
      expect(
        find.textContaining('Changing base currency does not auto-convert'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('settings-budget-field')),
        '2,345.67',
      );
      await tester.tap(find.byKey(const ValueKey('settings-save-budget')));
      await tester.pumpAndSettle();

      expect(store.current.monthlyBudgetMinor, 234567);
      expect(store.current.baseCurrency, CurrencyCode.USD);
      expect(find.text(r'Budget saved: $2,345.67 (USD)'), findsOneWidget);
    },
  );

  testWidgets('rejects invalid budget input without overwriting saved budget', (
    tester,
  ) async {
    final store = InMemoryUserPreferencesStore();

    await tester.pumpWidget(buildSettings(prefsStore: store));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('settings-budget-field')),
      '12.345',
    );
    await tester.tap(find.byKey(const ValueKey('settings-save-budget')));
    await tester.pumpAndSettle();

    expect(find.text('Use at most 2 decimal places.'), findsOneWidget);
    expect(store.current.monthlyBudgetMinor, 150000);
    expect(find.textContaining('Budget saved:'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('settings-budget-field')),
      '0',
    );
    await tester.tap(find.byKey(const ValueKey('settings-save-budget')));
    await tester.pumpAndSettle();

    expect(find.text('Amount must be greater than zero.'), findsOneWidget);
    expect(store.current.monthlyBudgetMinor, 150000);
  });

  testWidgets(
    'changing base currency keeps saved budget figure and updates providers',
    (tester) async {
      final store = InMemoryUserPreferencesStore();

      await tester.pumpWidget(buildSettings(prefsStore: store));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('settings-budget-field')),
        '2000',
      );
      await tester.tap(find.byKey(const ValueKey('settings-save-budget')));
      await tester.pumpAndSettle();
      expect(store.current.monthlyBudgetMinor, 200000);

      await tester.tap(find.byKey(const ValueKey('settings-currency-EUR')));
      await tester.pumpAndSettle();

      expect(store.current.baseCurrency, CurrencyCode.EUR);
      expect(store.current.monthlyBudgetMinor, 200000);
      expect(find.text('Monthly budget (EUR)'), findsOneWidget);
      expect(find.textContaining('Base currency set to EUR'), findsOneWidget);
      expect(find.textContaining('€2,000.00'), findsWidgets);
      expect(find.textContaining('not auto-converted'), findsWidgets);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(container.read(baseCurrencyProvider), CurrencyCode.EUR);
      final budget = container.read(monthlyBudgetProvider);
      expect(budget.currency, CurrencyCode.EUR);
      expect(budget.limitMinor, 200000);
    },
  );

  testWidgets(
    'shows friendly mapped auth error instead of raw PostgrestException',
    (tester) async {
      await tester.pumpWidget(
        buildSettings(
          prefsStore: InMemoryUserPreferencesStore(),
          configured: true,
          authRepository: _StreamErrorAuthRepository(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Could not load account state. '
          'You do not have permission to sync this change.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.textContaining('42501'), findsNothing);
      expect(find.textContaining('permission denied for table'), findsNothing);
    },
  );
}
