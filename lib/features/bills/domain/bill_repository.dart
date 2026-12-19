import 'recurring_bill.dart';

/// Contract for reading and mutating recurring bills offline-first.
///
/// Pure Dart only.
abstract class BillRepository {
  /// Emits all non-deleted bills, including paused bills, so management UI can
  /// reactivate them. Callers displaying upcoming bills filter by `isActive`.
  Stream<List<RecurringBill>> watchBills();

  /// Inserts a new bill or replaces an existing one, marking it pending sync.
  Future<void> upsertBill(RecurringBill bill);

  /// Marks a bill as soft-deleted (`isDeleted = true`, `syncStatus = pending`).
  Future<void> softDeleteBill(String id);
}
