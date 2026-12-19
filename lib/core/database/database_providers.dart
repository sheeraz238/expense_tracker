import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'app_database.dart';
import 'daos/bill_dao.dart';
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

final billDaoProvider = Provider<BillDao>(
  (ref) => ref.watch(appDatabaseProvider).billDao,
);

/// Rows with `sync_status = 'pending'` (expenses only; legacy count).
final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(expenseDaoProvider).watchPendingSyncCount();
});

/// Expenses + bills whose latest sync attempt failed.
final failedSyncCountProvider = StreamProvider<int>((ref) {
  final expenses = ref.watch(expenseDaoProvider).watchFailedSyncCount();
  final bills = ref.watch(billDaoProvider).watchFailedBillCount();
  return _combineCounts(expenses, bills);
});

/// All expenses + bills that still need to be pushed (`pending` or `failed`).
final unsyncedSyncCountProvider = StreamProvider<int>((ref) {
  final expenses = ref.watch(expenseDaoProvider).watchUnsyncedCount();
  final bills = ref.watch(billDaoProvider).watchUnsyncedBillCount();
  return _combineCounts(expenses, bills);
});

/// Sums two count streams, cancelling both subscriptions when unsubscribed.
Stream<int> _combineCounts(Stream<int> first, Stream<int> second) {
  late final StreamController<int> controller;
  StreamSubscription<int>? firstSubscription;
  StreamSubscription<int>? secondSubscription;
  int? firstValue;
  int? secondValue;
  var completed = 0;

  void emitIfReady() {
    if (firstValue != null && secondValue != null && !controller.isClosed) {
      controller.add(firstValue! + secondValue!);
    }
  }

  void handleDone() {
    completed++;
    if (completed == 2 && !controller.isClosed) {
      controller.close();
    }
  }

  controller = StreamController<int>(
    onListen: () {
      firstSubscription = first.listen(
        (value) {
          firstValue = value;
          emitIfReady();
        },
        onError: controller.addError,
        onDone: handleDone,
      );
      secondSubscription = second.listen(
        (value) {
          secondValue = value;
          emitIfReady();
        },
        onError: controller.addError,
        onDone: handleDone,
      );
    },
    onCancel: () async {
      await firstSubscription?.cancel();
      await secondSubscription?.cancel();
    },
  );
  return controller.stream;
}
