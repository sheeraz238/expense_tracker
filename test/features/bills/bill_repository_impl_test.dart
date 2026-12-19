import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/features/bills/data/bill_repository_impl.dart';
import 'package:expense_tracker/features/bills/domain/recurring_bill.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late BillRepositoryImpl repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = BillRepositoryImpl(db.billDao);
  });

  tearDown(() async {
    await db.close();
  });

  RecurringBill buildBill({
    required String id,
    String title = 'Rent',
    int amountMinor = 120000,
    CurrencyCode currency = CurrencyCode.USD,
    ExpenseCategory category = ExpenseCategory.bills,
    int dueDayOfMonth = 5,
    bool isActive = true,
  }) {
    final timestamp = DateTime.utc(2026, 12, 18, 10, 30, 45, 123);
    return RecurringBill(
      id: id,
      title: title,
      amountMinor: amountMinor,
      currency: currency,
      category: category,
      dueDayOfMonth: dueDayOfMonth,
      isActive: isActive,
      updatedAt: timestamp,
    );
  }

  test('upsertBill persists and emits exact fields as pending sync', () async {
    final firstEmission = repository.watchBills().first;
    expect(await firstEmission, isEmpty);

    final bill = buildBill(
      id: 'bill-1',
      title: 'Fiber Internet',
      amountMinor: 5499,
      currency: CurrencyCode.EUR,
      category: ExpenseCategory.bills,
      dueDayOfMonth: 15,
    );
    await repository.upsertBill(bill);

    final stored = await repository.watchBills().first;
    expect(stored, hasLength(1));

    final row = stored.single;
    expect(row.id, bill.id);
    expect(row.title, 'Fiber Internet');
    expect(row.amountMinor, 5499);
    expect(row.currency, CurrencyCode.EUR);
    expect(row.category, ExpenseCategory.bills);
    expect(row.dueDayOfMonth, 15);
    expect(row.isActive, isTrue);
    expect(row.isDeleted, isFalse);
    expect(row.syncStatus, SyncStatus.pending);
    expect(row.updatedAt.isUtc, isTrue);

    final rawRow = await db.billDao.getById('bill-1');
    expect(rawRow, isNotNull);
    expect(rawRow!.updatedAt.isUtc, isTrue);
    expect(rawRow.syncStatus, 'pending');
  });

  test(
    'upsertBill updates existing bill, supports pausing, and resets pending',
    () async {
      final original = buildBill(id: 'bill-2', title: 'Gym', amountMinor: 3000);
      await repository.upsertBill(original);

      final syncedTime = DateTime.utc(2026, 12, 1);
      await (db.update(
        db.recurringBills,
      )..where((t) => t.id.equals('bill-2'))).write(
        RecurringBillsCompanion(
          syncStatus: const Value('synced'),
          updatedAt: Value(syncedTime),
          retryCount: const Value(3),
        ),
      );
      expect((await db.billDao.getById('bill-2'))!.syncStatus, 'synced');
      expect((await db.billDao.getById('bill-2'))!.retryCount, 3);

      await repository.upsertBill(
        original.copyWith(
          title: 'Gym & Fitness',
          amountMinor: 3500,
          currency: CurrencyCode.GBP,
          category: ExpenseCategory.health,
          dueDayOfMonth: 28,
          isActive: false,
        ),
      );

      final stored = await repository.watchBills().first;
      expect(stored, hasLength(1));
      final updated = stored.single;
      expect(updated.title, 'Gym & Fitness');
      expect(updated.amountMinor, 3500);
      expect(updated.currency, CurrencyCode.GBP);
      expect(updated.category, ExpenseCategory.health);
      expect(updated.dueDayOfMonth, 28);
      expect(updated.isActive, isFalse);
      expect(updated.syncStatus, SyncStatus.pending);
      expect(updated.updatedAt.isAfter(syncedTime), isTrue);
      expect((await db.billDao.getById('bill-2'))!.retryCount, 0);
    },
  );

  test(
    'softDeleteBill hides row from stream but keeps it in SQLite as pending',
    () async {
      await repository.upsertBill(buildBill(id: 'bill-3', title: 'Netflix'));

      await (db.update(
        db.recurringBills,
      )..where((t) => t.id.equals('bill-3'))).write(
        const RecurringBillsCompanion(
          syncStatus: Value('failed'),
          retryCount: Value(2),
        ),
      );

      await repository.softDeleteBill('bill-3');

      expect(await repository.watchBills().first, isEmpty);

      final rawRow = await db.billDao.getById('bill-3');
      expect(rawRow, isNotNull);
      expect(rawRow!.isDeleted, isTrue);
      expect(rawRow.syncStatus, 'pending');
      expect(rawRow.retryCount, 0);
      expect(rawRow.updatedAt.isUtc, isTrue);
    },
  );

  test('upsertBill rejects dueDayOfMonth outside 1..31', () async {
    await expectLater(
      repository.upsertBill(buildBill(id: 'bad', dueDayOfMonth: 0)),
      throwsArgumentError,
    );
    await expectLater(
      repository.upsertBill(buildBill(id: 'bad', dueDayOfMonth: 32)),
      throwsArgumentError,
    );
    expect(await repository.watchBills().first, isEmpty);
  });
}
