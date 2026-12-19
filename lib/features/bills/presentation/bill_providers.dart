import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart'
    show billDaoProvider, uuidProvider;
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/presentation/sync_providers.dart';
import '../../settings/presentation/auth_providers.dart';
import '../data/bill_repository_impl.dart';
import '../domain/bill_repository.dart';
import '../domain/bill_schedule_helper.dart';
import '../domain/recurring_bill.dart';

final billRepositoryProvider = Provider<BillRepository>(
  (ref) => BillRepositoryImpl(ref.watch(billDaoProvider)),
);

/// Emits all non-deleted bills (including paused bills).
final billsStreamProvider = StreamProvider<List<RecurringBill>>((ref) {
  final repository = ref.watch(billRepositoryProvider);
  return repository.watchBills();
});

/// Injectable clock so due-date countdowns are deterministic in tests.
final billClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// An active bill paired with its computed next due schedule.
class UpcomingBill {
  const UpcomingBill({required this.bill, required this.schedule});

  final RecurringBill bill;
  final BillSchedule schedule;
}

/// Active, non-deleted bills sorted by nearest due date.
final upcomingBillsProvider = Provider<List<UpcomingBill>>((ref) {
  final bills = ref.watch(billsStreamProvider).value ?? const <RecurringBill>[];
  final now = ref.watch(billClockProvider)();

  final upcoming =
      bills
          .where((bill) => bill.isActive && !bill.isDeleted)
          .map(
            (bill) => UpcomingBill(
              bill: bill,
              schedule: BillScheduleHelper.scheduleFor(
                dueDayOfMonth: bill.dueDayOfMonth,
                now: now,
              ),
            ),
          )
          .toList()
        ..sort((a, b) {
          final daysCompare = a.schedule.daysRemaining.compareTo(
            b.schedule.daysRemaining,
          );
          if (daysCompare != 0) {
            return daysCompare;
          }
          final dueDateCompare = a.schedule.dueDate.compareTo(
            b.schedule.dueDate,
          );
          if (dueDateCompare != 0) {
            return dueDateCompare;
          }
          final amountCompare = b.bill.amountMinor.compareTo(
            a.bill.amountMinor,
          );
          if (amountCompare != 0) {
            return amountCompare;
          }
          return a.bill.title.compareTo(b.bill.title);
        });

  return List.unmodifiable(upcoming);
});

final billsControllerProvider =
    NotifierProvider<BillsController, AsyncValue<void>>(BillsController.new);

class BillsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> addBill({
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,
    required int dueDayOfMonth,
    bool isActive = true,
  }) async {
    state = const AsyncLoading();
    final repository = ref.read(billRepositoryProvider);
    final uuid = ref.read(uuidProvider);

    final result = await AsyncValue.guard(() async {
      final nowUtc = DateTime.now().toUtc();
      final bill = RecurringBill(
        id: uuid.v4(),
        title: title.trim(),
        amountMinor: amountMinor,
        currency: currency,
        category: category,
        dueDayOfMonth: dueDayOfMonth,
        isActive: isActive,
        updatedAt: nowUtc,
        syncStatus: SyncStatus.pending,
      );
      await repository.upsertBill(bill);
    });

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  Future<bool> updateBill(
    RecurringBill existing, {
    required String title,
    required int amountMinor,
    required CurrencyCode currency,
    required ExpenseCategory category,
    required int dueDayOfMonth,
    required bool isActive,
  }) async {
    state = const AsyncLoading();
    final repository = ref.read(billRepositoryProvider);

    final result = await AsyncValue.guard(() async {
      final updated = existing.copyWith(
        title: title.trim(),
        amountMinor: amountMinor,
        currency: currency,
        category: category,
        dueDayOfMonth: dueDayOfMonth,
        isActive: isActive,
        updatedAt: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      );
      await repository.upsertBill(updated);
    });

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  Future<bool> setActive(RecurringBill bill, bool isActive) async {
    if (bill.isActive == isActive) {
      return true;
    }
    state = const AsyncLoading();
    final repository = ref.read(billRepositoryProvider);

    final result = await AsyncValue.guard(() async {
      final updated = bill.copyWith(
        isActive: isActive,
        updatedAt: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      );
      await repository.upsertBill(updated);
    });

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  Future<bool> softDeleteBill(String id) async {
    state = const AsyncLoading();
    final repository = ref.read(billRepositoryProvider);

    final result = await AsyncValue.guard(() => repository.softDeleteBill(id));

    state = result;
    if (!result.hasError) {
      _triggerOpportunisticSync();
    }
    return !result.hasError;
  }

  void _triggerOpportunisticSync() {
    if (!ref.read(isSupabaseConfiguredProvider)) {
      return;
    }
    if (ref.read(authRepositoryProvider).currentUser == null) {
      return;
    }
    ref.read(syncControllerProvider.notifier).triggerOpportunisticSync();
  }
}
