import 'package:expense_tracker/features/bills/data/bill_remote_dto.dart';
import 'package:expense_tracker/features/bills/domain/recurring_bill.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  RecurringBill buildBill({
    String id = 'bill-1',
    String title = 'Internet',
    int amountMinor = 5000,
    CurrencyCode currency = CurrencyCode.USD,
    ExpenseCategory category = ExpenseCategory.bills,
    int dueDayOfMonth = 15,
    bool isActive = true,
    bool isDeleted = false,
    DateTime? updatedAt,
    SyncStatus syncStatus = SyncStatus.pending,
    int retryCount = 0,
  }) {
    return RecurringBill(
      id: id,
      title: title,
      amountMinor: amountMinor,
      currency: currency,
      category: category,
      dueDayOfMonth: dueDayOfMonth,
      isActive: isActive,
      isDeleted: isDeleted,
      updatedAt: updatedAt ?? DateTime.utc(2026, 12, 19, 9, 45, 30, 250),
      syncStatus: syncStatus,
      retryCount: retryCount,
    );
  }

  test('toRemoteJson emits integer amount_minor/due_day_of_month, booleans, and UTC ISO updated_at', () {
    final bill = buildBill(
      id: 'bill-remote',
      title: 'Fiber Internet',
      amountMinor: 12999,
      currency: CurrencyCode.EUR,
      category: ExpenseCategory.bills,
      dueDayOfMonth: 31,
      isActive: false,
      isDeleted: true,
    );

    final json = BillRemoteDto.toRemoteJson(bill, 'user-1');

    expect(json['id'], 'bill-remote');
    expect(json['user_id'], 'user-1');
    expect(json['title'], 'Fiber Internet');
    expect(json['amount_minor'], isA<int>());
    expect(json['amount_minor'], 12999);
    expect(json['currency_code'], 'EUR');
    expect(json['category'], 'bills');
    expect(json['due_day_of_month'], isA<int>());
    expect(json['due_day_of_month'], 31);
    expect(json['is_active'], isFalse);
    expect(json['is_deleted'], isTrue);
    expect(json['updated_at'], '2026-12-19T09:45:30.250Z');
  });

  test('fromRemoteJson parses UTC date, due day, booleans, and marks synced with retryCount 0', () {
    final bill = BillRemoteDto.fromRemoteJson({
      'id': 'bill-2',
      'user_id': 'user-1',
      'title': 'Gym',
      'amount_minor': 3000,
      'currency_code': 'GBP',
      'category': 'health',
      'due_day_of_month': 28,
      'is_active': false,
      'is_deleted': true,
      'updated_at': '2026-12-19T11:00:00.000Z',
    });

    expect(bill.id, 'bill-2');
    expect(bill.title, 'Gym');
    expect(bill.amountMinor, 3000);
    expect(bill.currency, CurrencyCode.GBP);
    expect(bill.category, ExpenseCategory.health);
    expect(bill.dueDayOfMonth, 28);
    expect(bill.isActive, isFalse);
    expect(bill.isDeleted, isTrue);
    expect(bill.updatedAt, DateTime.utc(2026, 12, 19, 11));
    expect(bill.updatedAt.isUtc, isTrue);
    expect(bill.syncStatus, SyncStatus.synced);
    expect(bill.retryCount, 0);
  });

  test(
    'fromRemoteJson handles active non-deleted row and unknown category',
    () {
      final bill = BillRemoteDto.fromRemoteJson({
        'id': 'bill-3',
        'title': 'Rent',
        'amount_minor': 150000,
        'currency_code': 'PKR',
        'category': 'unexpected',
        'due_day_of_month': 1,
        'is_active': true,
        'is_deleted': false,
        'updated_at': '2026-12-01T00:00:00Z',
      });

      expect(bill.category, ExpenseCategory.other);
      expect(bill.isActive, isTrue);
      expect(bill.isDeleted, isFalse);
      expect(bill.dueDayOfMonth, 1);
    },
  );

  test('fromRemoteJson rejects malformed required fields', () {
    expect(
      () => BillRemoteDto.fromRemoteJson({
        'id': 'bill-bad',
        'title': 'Bad',
        'amount_minor': '5000',
        'currency_code': 'USD',
        'category': 'bills',
        'due_day_of_month': 5,
        'is_active': true,
        'is_deleted': false,
        'updated_at': '2026-12-01T00:00:00Z',
      }),
      throwsFormatException,
    );
    expect(
      () => BillRemoteDto.fromRemoteJson({
        'id': 'bill-bad',
        'title': 'Bad',
        'amount_minor': 5000,
        'currency_code': 'USD',
        'category': 'bills',
        'due_day_of_month': 5,
        'is_active': true,
        'is_deleted': false,
        'updated_at': 'not-a-date',
      }),
      throwsFormatException,
    );
  });
}
