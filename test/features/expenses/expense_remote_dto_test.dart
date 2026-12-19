import 'package:expense_tracker/features/expenses/data/expense_remote_dto.dart';
import 'package:expense_tracker/features/expenses/domain/expense.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Expense buildExpense({
    String id = 'exp-1',
    int amountMinor = 1250,
    String? receiptRemotePath,
    DateTime? expenseDate,
    DateTime? warrantyExpiresAt,
    DateTime? updatedAt,
  }) {
    return Expense(
      id: id,
      title: 'Coffee',
      amountMinor: amountMinor,
      currency: CurrencyCode.USD,
      category: ExpenseCategory.food,
      expenseDate: expenseDate ?? DateTime.utc(2026, 12, 19, 8, 30),
      receiptLocalPath: '/device/receipts/exp-1.jpg',
      receiptRemotePath: receiptRemotePath,
      warrantyExpiresAt: warrantyExpiresAt,
      updatedAt: updatedAt ?? DateTime.utc(2026, 12, 19, 9, 45, 30, 250),
    );
  }

  test('toRemoteJson emits integer amount_minor and UTC ISO timestamps', () {
    final expense = buildExpense(
      amountMinor: 12999,
      receiptRemotePath: 'user-1/exp-1.jpg',
      warrantyExpiresAt: DateTime.utc(2027, 1, 2, 3, 4, 5),
    );

    final json = ExpenseRemoteDto.toRemoteJson(expense, 'user-1');

    expect(json['id'], 'exp-1');
    expect(json['user_id'], 'user-1');
    expect(json['title'], 'Coffee');
    expect(json['amount_minor'], isA<int>());
    expect(json['amount_minor'], 12999);
    expect(json['currency_code'], 'USD');
    expect(json['category'], 'food');
    expect(json['expense_date'], '2026-12-19T08:30:00.000Z');
    expect(json['warranty_expires_at'], '2027-01-02T03:04:05.000Z');
    expect(json['receipt_remote_path'], 'user-1/exp-1.jpg');
    expect(json['is_deleted'], isFalse);
    expect(json['updated_at'], '2026-12-19T09:45:30.250Z');
  });

  test('toRemoteJson explicitly includes null receipt_remote_path', () {
    final json = ExpenseRemoteDto.toRemoteJson(
      buildExpense(receiptRemotePath: null),
      'user-1',
    );

    expect(json.containsKey('receipt_remote_path'), isTrue);
    expect(json['receipt_remote_path'], isNull);
    expect(json['warranty_expires_at'], isNull);
  });

  test('fromRemoteJson parses UTC dates, soft-delete, and synced status', () {
    final expense = ExpenseRemoteDto.fromRemoteJson({
      'id': 'exp-2',
      'user_id': 'user-1',
      'title': 'Headphones',
      'amount_minor': 9900,
      'currency_code': 'EUR',
      'category': 'shopping',
      'expense_date': '2026-12-18T10:30:00.000Z',
      'receipt_remote_path': 'user-1/exp-2.jpg',
      'warranty_expires_at': '2027-12-18T00:00:00.000Z',
      'is_deleted': true,
      'updated_at': '2026-12-19T11:00:00.000Z',
    });

    expect(expense.id, 'exp-2');
    expect(expense.title, 'Headphones');
    expect(expense.amountMinor, 9900);
    expect(expense.currency, CurrencyCode.EUR);
    expect(expense.category, ExpenseCategory.shopping);
    expect(expense.expenseDate, DateTime.utc(2026, 12, 18, 10, 30));
    expect(expense.expenseDate.isUtc, isTrue);
    expect(expense.receiptLocalPath, isNull);
    expect(expense.receiptRemotePath, 'user-1/exp-2.jpg');
    expect(expense.warrantyExpiresAt, DateTime.utc(2027, 12, 18));
    expect(expense.isDeleted, isTrue);
    expect(expense.updatedAt, DateTime.utc(2026, 12, 19, 11));
    expect(expense.syncStatus, SyncStatus.synced);
    expect(expense.retryCount, 0);
  });

  test('fromRemoteJson handles explicit null receipt and warranty dates', () {
    final expense = ExpenseRemoteDto.fromRemoteJson({
      'id': 'exp-3',
      'title': 'Rent',
      'amount_minor': 150000,
      'currency_code': 'PKR',
      'category': 'bills',
      'expense_date': '2026-12-01T00:00:00Z',
      'receipt_remote_path': null,
      'warranty_expires_at': null,
      'is_deleted': false,
      'updated_at': '2026-12-01T00:00:00Z',
    });

    expect(expense.receiptRemotePath, isNull);
    expect(expense.warrantyExpiresAt, isNull);
    expect(expense.isDeleted, isFalse);
  });
}
