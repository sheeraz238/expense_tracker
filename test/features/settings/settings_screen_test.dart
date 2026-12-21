import 'dart:async';

import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/core/database/database_providers.dart';
import 'package:expense_tracker/core/network/connectivity_providers.dart';
import 'package:expense_tracker/core/theme/app_theme.dart';
import 'package:expense_tracker/features/bills/data/bill_remote_data_source.dart';
import 'package:expense_tracker/features/bills/domain/recurring_bill.dart';
import 'package:expense_tracker/features/expenses/data/expense_mapper.dart';
import 'package:expense_tracker/features/expenses/data/expense_remote_data_source.dart';
import 'package:expense_tracker/features/expenses/data/sync_cursor_store.dart';
import 'package:expense_tracker/features/expenses/data/sync_engine.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:expense_tracker/features/expenses/presentation/sync_providers.dart';
import 'package:expense_tracker/features/settings/data/user_preferences_store.dart';
import 'package:expense_tracker/features/settings/domain/auth_repository.dart';
import 'package:expense_tracker/features/settings/presentation/auth_providers.dart';
import 'package:expense_tracker/features/settings/presentation/user_preferences_providers.dart';
import 'package:expense_tracker/features/settings/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({AuthUser? initialUser, this.signInError})
    : _user = initialUser;

  final StreamController<AuthUser?> _changes =
      StreamController<AuthUser?>.broadcast();
  AuthFailure? signInError;
  AuthSignUpResult? signUpResult;
  int signOutCalls = 0;
  AuthUser? _user;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield _user;
    yield* _changes.stream;
  }

  void _setUser(AuthUser? user) {
    _user = user;
    if (!_changes.isClosed) {
      _changes.add(user);
    }
  }

  @override
  Future<AuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final error = signInError;
    if (error != null) {
      throw error;
    }
    final user = AuthUser(id: 'user-1', email: email);
    _setUser(user);
    return user;
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final configured = signUpResult;
    if (configured != null) {
      if (!configured.requiresEmailConfirmation) {
        _setUser(configured.user);
      }
      return configured;
    }
    final user = AuthUser(id: 'user-1', email: email);
    _setUser(user);
    return AuthSignUpResult(user: user);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _setUser(null);
  }

  Future<void> dispose() => _changes.close();
}

class _FakeRemoteDataSource implements ExpenseRemoteDataSource {
  int fetchUpdatedSinceCalls = 0;

  @override
  Future<Expense?> fetchRemoteExpense(String id) async => null;

  @override
  Future<void> upsertExpense(Expense expense, String userId) async {}

  @override
  Future<List<Expense>> fetchUpdatedSince(DateTime? sinceUtc) async {
    fetchUpdatedSinceCalls++;
    return const <Expense>[];
  }

  @override
  Future<String> uploadReceipt({
    required String userId,
    required String expenseId,
    required String localPath,
  }) async {
    return '$userId/$expenseId.jpg';
  }
}

class _FakeBillRemoteDataSource implements BillRemoteDataSource {
  int fetchUpdatedSinceCalls = 0;

  @override
  Future<RecurringBill?> fetchRemoteBill(String id) async => null;

  @override
  Future<void> upsertBill(RecurringBill bill, String userId) async {}

  @override
  Future<List<RecurringBill>> fetchUpdatedSince(DateTime? sinceUtc) async {
    fetchUpdatedSinceCalls++;
    return const <RecurringBill>[];
  }
}

void main() {
  late AppDatabase db;
  late InMemorySyncCursorStore cursorStore;
  late _FakeRemoteDataSource remote;
  late _FakeBillRemoteDataSource billRemote;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    cursorStore = InMemorySyncCursorStore();
    remote = _FakeRemoteDataSource();
    billRemote = _FakeBillRemoteDataSource();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildSettings({
    required _FakeAuthRepository auth,
    bool configured = true,
    int unsyncedCount = 0,
    int failedCount = 0,
  }) {
    return ProviderScope(
      overrides: [
        isSupabaseConfiguredProvider.overrideWithValue(configured),
        authRepositoryProvider.overrideWithValue(auth),
        appDatabaseProvider.overrideWithValue(db),
        syncCursorStoreProvider.overrideWithValue(cursorStore),
        userPreferencesStoreProvider.overrideWithValue(
          InMemoryUserPreferencesStore(),
        ),
        unsyncedSyncCountProvider.overrideWith(
          (ref) => Stream<int>.value(unsyncedCount),
        ),
        failedSyncCountProvider.overrideWith(
          (ref) => Stream<int>.value(failedCount),
        ),
        connectivityOnlineProvider.overrideWith(
          (ref) => Stream<bool>.value(true),
        ),
        syncEngineProvider.overrideWithValue(
          SyncEngine(
            expenseDao: db.expenseDao,
            remoteDataSource: remote,
            billDao: db.billDao,
            billRemoteDataSource: billRemote,
            cursorStore: cursorStore,
            isConfigured: () => configured,
            currentUserId: () => auth.currentUser?.id,
            isOnline: () async => true,
            receiptFileExists: (_) => true,
          ),
        ),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
    );
  }

  testWidgets('shows unconfigured notice when Supabase values are absent', (
    tester,
  ) async {
    final auth = _FakeAuthRepository();
    addTearDown(auth.dispose);

    await tester.pumpWidget(buildSettings(auth: auth, configured: false));
    await tester.pumpAndSettle();

    expect(find.text('Account & Cloud Sync'), findsOneWidget);
    expect(find.text('Cloud sync is not configured'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-email-field')), findsNothing);
  });

  testWidgets('signed-out email sign-in shows inline error from repository', (
    tester,
  ) async {
    final auth = _FakeAuthRepository(
      signInError: const AuthFailure('Invalid login credentials'),
    );
    addTearDown(auth.dispose);

    await tester.pumpWidget(buildSettings(auth: auth));
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('settings-email-field')),
      'alice@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('settings-password-field')),
      'secret123',
    );
    await tester.ensureVisible(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid login credentials'), findsOneWidget);
  });

  testWidgets('signed-in view shows email, last synced, and Sync Now runs', (
    tester,
  ) async {
    final auth = _FakeAuthRepository(
      initialUser: const AuthUser(id: 'user-1', email: 'alice@example.com'),
    );
    addTearDown(auth.dispose);

    await tester.pumpWidget(buildSettings(auth: auth));
    await tester.pumpAndSettle();

    expect(find.text('alice@example.com'), findsOneWidget);
    expect(find.text('Last synced'), findsOneWidget);
    expect(find.text('Not synced yet'), findsNothing);
    expect(find.text('All changes synced'), findsOneWidget);
    final callsAfterSignInSync = remote.fetchUpdatedSinceCalls;

    await tester.ensureVisible(find.text('Sync Now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sync Now'));
    await tester.pumpAndSettle();

    expect(remote.fetchUpdatedSinceCalls, callsAfterSignInSync + 1);
  });

  testWidgets(
    'sign-out warns when unsynced rows exist, clears cursor, keeps Drift rows',
    (tester) async {
      final timestamp = DateTime.utc(2026, 12, 19, 10);
      final pendingExpense = Expense(
        id: 'exp-pending',
        title: 'Pending Lunch',
        amountMinor: 950,
        currency: CurrencyCode.USD,
        category: ExpenseCategory.food,
        expenseDate: timestamp,
        updatedAt: timestamp,
        syncStatus: SyncStatus.failed,
        retryCount: 5,
      );
      await db.expenseDao.upsertExpense(
        ExpenseMapper.toCompanion(
          pendingExpense,
          updatedAtUtc: timestamp,
          syncStatus: SyncStatus.failed,
        ),
      );
      await cursorStore.prepareForUser('user-1');
      await cursorStore.saveLastPulledAtUtc(
        userId: 'user-1',
        lastPulledAtUtc: timestamp,
      );
      await cursorStore.saveBillsCursor(
        userId: 'user-1',
        lastBillsPulledAtUtc: timestamp,
      );

      final auth = _FakeAuthRepository(
        initialUser: const AuthUser(id: 'user-1', email: 'alice@example.com'),
      );
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        buildSettings(auth: auth, unsyncedCount: 1, failedCount: 1),
      );
      await tester.pumpAndSettle();

      expect(find.text('alice@example.com'), findsOneWidget);
      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();

      expect(find.text('Sign out with unsynced changes?'), findsOneWidget);
      expect(
        find.textContaining('You have 1 unsynced change.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(auth.signOutCalls, 0);

      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Sign Out'),
        ),
      );
      await tester.pumpAndSettle();

      expect(auth.signOutCalls, 1);
      expect(auth.currentUser, isNull);
      expect(cursorStore.userId, isNull);
      expect(cursorStore.lastPulledAtUtc, isNull);
      expect(cursorStore.lastBillsPulledAtUtc, isNull);

      final preserved = await db.expenseDao.getById('exp-pending');
      expect(preserved, isNotNull);
      expect(preserved!.title, 'Pending Lunch');
      expect(preserved.isDeleted, isFalse);
      expect(find.text('Sign In'), findsOneWidget);
    },
  );
}
