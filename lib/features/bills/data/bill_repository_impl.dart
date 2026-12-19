import '../../../core/database/daos/bill_dao.dart';
import '../../expenses/domain/expense_enums.dart';
import '../domain/bill_repository.dart';
import '../domain/recurring_bill.dart';
import 'bill_mapper.dart';

/// Offline-first [BillRepository] backed by Drift (SQLite).
///
/// Every write records `syncStatus = pending` with a fresh UTC `updatedAt`.
/// Rows are never hard-deleted here.
class BillRepositoryImpl implements BillRepository {
  BillRepositoryImpl(this._billDao);

  final BillDao _billDao;

  @override
  Stream<List<RecurringBill>> watchBills() {
    return _billDao.watchBills().map(
      (rows) => rows.map(BillMapper.toDomain).toList(growable: false),
    );
  }

  @override
  Future<void> upsertBill(RecurringBill bill) async {
    await _billDao.upsertBill(
      BillMapper.toCompanion(
        bill.copyWith(syncStatus: SyncStatus.pending, retryCount: 0),
        updatedAtUtc: DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      ),
    );
  }

  @override
  Future<void> softDeleteBill(String id) async {
    await _billDao.softDeleteBill(id, updatedAtUtc: DateTime.now().toUtc());
  }
}
