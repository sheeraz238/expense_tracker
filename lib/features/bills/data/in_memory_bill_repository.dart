import 'dart:async';

import '../../expenses/domain/expense_enums.dart';
import '../domain/bill_repository.dart';
import '../domain/recurring_bill.dart';

/// In-memory [BillRepository] for widget tests and previews.
class InMemoryBillRepository implements BillRepository {
  InMemoryBillRepository({List<RecurringBill> initialBills = const []}) {
    for (final bill in initialBills) {
      _items[bill.id] = bill;
    }
    _controller = StreamController<List<RecurringBill>>.broadcast(
      onListen: _emit,
    );
  }

  final Map<String, RecurringBill> _items = {};
  late final StreamController<List<RecurringBill>> _controller;

  /// Exposes all rows including soft-deleted ones for verification.
  List<RecurringBill> get allRecords => List.unmodifiable(_items.values);

  List<RecurringBill> _nonDeletedSorted() {
    final bills = _items.values.where((bill) => !bill.isDeleted).toList()
      ..sort((a, b) {
        final dueCompare = a.dueDayOfMonth.compareTo(b.dueDayOfMonth);
        if (dueCompare != 0) {
          return dueCompare;
        }
        return a.title.compareTo(b.title);
      });
    return List.unmodifiable(bills);
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_nonDeletedSorted());
    }
  }

  @override
  Stream<List<RecurringBill>> watchBills() {
    return Stream<List<RecurringBill>>.multi((multi) {
      multi.add(_nonDeletedSorted());
      final subscription = _controller.stream.listen(
        multi.add,
        onError: multi.addError,
        onDone: multi.close,
      );
      multi.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> upsertBill(RecurringBill bill) async {
    if (bill.dueDayOfMonth < 1 || bill.dueDayOfMonth > 31) {
      throw ArgumentError.value(
        bill.dueDayOfMonth,
        'dueDayOfMonth',
        'Must be between 1 and 31',
      );
    }
    _items[bill.id] = bill.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
      retryCount: 0,
    );
    _emit();
  }

  @override
  Future<void> softDeleteBill(String id) async {
    final existing = _items[id];
    if (existing == null) {
      return;
    }
    _items[id] = existing.copyWith(
      isDeleted: true,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
      retryCount: 0,
    );
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}
