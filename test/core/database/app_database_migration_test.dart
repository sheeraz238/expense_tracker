import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'v1 database upgrades to v2 preserving expenses and rates and adding bills',
    () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
              CREATE TABLE expenses (
                id TEXT NOT NULL PRIMARY KEY,
                title TEXT NOT NULL,
                amount_minor INTEGER NOT NULL,
                currency_code TEXT NOT NULL,
                category TEXT NOT NULL,
                expense_date INTEGER NOT NULL,
                receipt_local_path TEXT,
                receipt_remote_path TEXT,
                warranty_expires_at INTEGER,
                is_deleted INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL,
                sync_status TEXT NOT NULL,
                retry_count INTEGER NOT NULL DEFAULT 0
              );
            ''');
            rawDb.execute('''
              CREATE TABLE exchange_rates (
                base_currency TEXT NOT NULL PRIMARY KEY,
                rates_json TEXT NOT NULL,
                last_fetched_at INTEGER NOT NULL
              );
            ''');
            rawDb.execute('''
              INSERT INTO expenses (
                id, title, amount_minor, currency_code, category,
                expense_date, is_deleted, updated_at, sync_status, retry_count
              ) VALUES (
                'legacy-expense', 'Legacy Coffee', 450, 'USD', 'food',
                1766000000000, 0, 1766000000000, 'pending', 0
              );
            ''');
            rawDb.execute('''
              INSERT INTO exchange_rates (base_currency, rates_json, last_fetched_at)
              VALUES ('USD', '{"EUR":0.92}', 1766000000000);
            ''');
            rawDb.execute('PRAGMA user_version = 1;');
          },
        ),
      );
      addTearDown(db.close);

      final expenses = await db.expenseDao.watchActiveExpenses().first;
      expect(expenses, hasLength(1));
      expect(expenses.single.id, 'legacy-expense');
      expect(expenses.single.amountMinor, 450);

      final rate = await db.exchangeRateDao.getExchangeRates('USD');
      expect(rate, isNotNull);
      expect(rate!.ratesJson, '{"EUR":0.92}');

      await db.billDao.upsertBill(
        RecurringBillsCompanion.insert(
          id: 'new-bill',
          title: 'Rent',
          amountMinor: 120000,
          currencyCode: 'USD',
          category: 'bills',
          dueDayOfMonth: 5,
          updatedAt: DateTime.utc(2026, 12, 19),
        ),
      );
      final bills = await db.billDao.watchBills().first;
      expect(bills, hasLength(1));
      expect(bills.single.title, 'Rent');

      final versionRow = await db
          .customSelect('PRAGMA user_version;')
          .getSingle();
      expect(versionRow.read<int>('user_version'), 2);
    },
  );
}
