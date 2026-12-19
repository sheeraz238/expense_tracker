import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'app_database.dart';
import 'daos/expense_dao.dart';

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final expenseDaoProvider = Provider<ExpenseDao>(
  (ref) => ref.watch(appDatabaseProvider).expenseDao,
);

/// Rows with `sync_status = 'pending'`.
final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(expenseDaoProvider).watchPendingSyncCount();
});

/// Rows with `sync_status = 'failed'`.
final failedSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(expenseDaoProvider).watchFailedSyncCount();
});

/// All rows that still need to be pushed (`pending` or `failed`).
final unsyncedSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(expenseDaoProvider).watchUnsyncedCount();
});
