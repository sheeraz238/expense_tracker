import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../core/database/database_providers.dart';
import '../../../core/errors/app_error_mapper.dart';
import '../../../core/errors/error_logger.dart';
import '../../../core/network/connectivity_providers.dart';
import '../../bills/data/bill_remote_data_source.dart';
import '../../settings/domain/auth_repository.dart';
import '../../settings/presentation/auth_providers.dart';
import '../data/expense_remote_data_source.dart';
import '../data/sync_cursor_store.dart';
import '../data/sync_engine.dart';

/// Overall sync state exposed to the UI.
enum SyncState {
  localOnly,
  idleSynced,
  pending,
  syncing,
  offlinePending,
  issue,
}

final expenseRemoteDataSourceProvider = Provider<ExpenseRemoteDataSource>((
  ref,
) {
  if (!ref.watch(isSupabaseConfiguredProvider)) {
    return const UnconfiguredExpenseRemoteDataSource();
  }
  return SupabaseExpenseRemoteDataSource(Supabase.instance.client);
});

final billRemoteDataSourceProvider = Provider<BillRemoteDataSource>((ref) {
  if (!ref.watch(isSupabaseConfiguredProvider)) {
    return const UnconfiguredBillRemoteDataSource();
  }
  return SupabaseBillRemoteDataSource(Supabase.instance.client);
});

final syncCursorStoreProvider = Provider<SyncCursorStore>(
  (ref) => SharedPreferencesSyncCursorStore(),
);

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final expenseDao = ref.watch(expenseDaoProvider);
  final remoteDataSource = ref.watch(expenseRemoteDataSourceProvider);
  final billDao = ref.watch(billDaoProvider);
  final billRemoteDataSource = ref.watch(billRemoteDataSourceProvider);
  final cursorStore = ref.watch(syncCursorStoreProvider);
  final connectivity = ref.watch(connectivityServiceProvider);

  return SyncEngine(
    expenseDao: expenseDao,
    remoteDataSource: remoteDataSource,
    billDao: billDao,
    billRemoteDataSource: billRemoteDataSource,
    cursorStore: cursorStore,
    isConfigured: () => ref.read(isSupabaseConfiguredProvider),
    currentUserId: () => ref.read(authRepositoryProvider).currentUser?.id,
    isOnline: () => connectivity.isConnected,
  );
});

class SyncRunState {
  const SyncRunState({
    this.isSyncing = false,
    this.lastSyncedAtUtc,
    this.errorMessage,
  });

  final bool isSyncing;
  final DateTime? lastSyncedAtUtc;
  final String? errorMessage;
}

final syncControllerProvider = NotifierProvider<SyncController, SyncRunState>(
  SyncController.new,
);

class SyncController extends Notifier<SyncRunState> {
  @override
  SyncRunState build() {
    ref.listen<AsyncValue<AuthUser?>>(authUserProvider, (previous, next) {
      final previousId = previous?.value?.id;
      final nextUser = next.value;
      final nextId = nextUser?.id;
      if (nextUser != null && nextId != previousId) {
        unawaited(_handleSignedIn(nextUser));
      } else if (previousId != null && nextId == null) {
        unawaited(_handleSignedOut());
      }
    });

    ref.listen<AsyncValue<bool>>(connectivityOnlineProvider, (previous, next) {
      final wasOnline = previous?.value;
      final isNowOnline = next.value;
      if (wasOnline == false && isNowOnline == true) {
        triggerOpportunisticSync();
      }
    });

    final current = ref.read(authRepositoryProvider).currentUser;
    if (current != null && ref.read(isSupabaseConfiguredProvider)) {
      unawaited(_loadStoredCursor(current));
    }
    return const SyncRunState();
  }

  Future<void> _handleSignedIn(AuthUser user) async {
    await _loadStoredCursor(user);
    await syncNow(manual: false);
  }

  Future<void> _loadStoredCursor(AuthUser user) async {
    if (!ref.read(isSupabaseConfiguredProvider)) {
      return;
    }
    try {
      final cursors = await ref
          .read(syncCursorStoreProvider)
          .prepareForUser(user.id);
      state = SyncRunState(
        isSyncing: state.isSyncing,
        lastSyncedAtUtc:
            cursors.lastExpensesPulledAtUtc ?? cursors.lastBillsPulledAtUtc,
        errorMessage: state.errorMessage,
      );
    } catch (_) {
      // Cursor persistence must never break the UI.
    }
  }

  Future<void> _handleSignedOut() async {
    if (ref.read(isSupabaseConfiguredProvider)) {
      try {
        await ref.read(syncCursorStoreProvider).clear();
      } catch (_) {
        // Best-effort cursor cleanup on sign-out.
      }
    }
    state = const SyncRunState();
  }

  /// Manual sync from the Settings button or tappable SyncBadge.
  Future<SyncResult> syncNow({bool manual = true}) async {
    final shouldAnimate =
        ref.read(isSupabaseConfiguredProvider) &&
        ref.read(authRepositoryProvider).currentUser != null;
    if (shouldAnimate) {
      state = SyncRunState(
        isSyncing: true,
        lastSyncedAtUtc: state.lastSyncedAtUtc,
      );
    }

    try {
      final result = await ref.read(syncEngineProvider).sync(manual: manual);
      if (!result.didRun) {
        state = SyncRunState(
          isSyncing: false,
          lastSyncedAtUtc: state.lastSyncedAtUtc,
        );
        return result;
      }

      final hasIssue = result.hasIssue;
      state = SyncRunState(
        isSyncing: false,
        lastSyncedAtUtc: hasIssue
            ? state.lastSyncedAtUtc
            : DateTime.now().toUtc(),
        errorMessage: hasIssue
            ? (result.errorMessage ?? 'Some changes could not sync.')
            : null,
      );
      return result;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sync run failed', error, stackTrace);
      final message = AppErrorMapper.userMessage(error);
      state = SyncRunState(
        isSyncing: false,
        lastSyncedAtUtc: state.lastSyncedAtUtc,
        errorMessage: message,
      );
      return SyncResult(didRun: true, errorMessage: message);
    }
  }

  /// Non-blocking opportunistic sync after auth/connectivity/local mutations.
  void triggerOpportunisticSync() {
    if (!ref.read(isSupabaseConfiguredProvider)) {
      return;
    }
    if (ref.read(authRepositoryProvider).currentUser == null) {
      return;
    }
    unawaited(syncNow(manual: false));
  }
}

/// Derived sync state consumed by the Home badge and Settings screen.
final syncStateProvider = Provider<SyncState>((ref) {
  final run = ref.watch(syncControllerProvider);
  final configured = ref.watch(isSupabaseConfiguredProvider);
  final user = ref.watch(authUserProvider).value;

  if (!configured || user == null) {
    return SyncState.localOnly;
  }
  if (run.isSyncing) {
    return SyncState.syncing;
  }

  final online = ref.watch(connectivityOnlineProvider).value ?? true;
  if (!online) {
    return SyncState.offlinePending;
  }

  final failedCount = ref.watch(failedSyncCountProvider).value ?? 0;
  final unsyncedCount = ref.watch(unsyncedSyncCountProvider).value ?? 0;
  if (failedCount > 0 || run.errorMessage != null) {
    return SyncState.issue;
  }
  if (unsyncedCount > 0) {
    return SyncState.pending;
  }
  return SyncState.idleSynced;
});
