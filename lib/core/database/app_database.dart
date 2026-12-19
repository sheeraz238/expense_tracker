import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'daos/bill_dao.dart';
import 'daos/exchange_rate_dao.dart';
import 'daos/expense_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Offline-first SQLite database powering PocketLedger.
@DriftDatabase(
  tables: [Expenses, ExchangeRates, RecurringBills],
  daos: [ExpenseDao, ExchangeRateDao, BillDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(recurringBills);
      } else if (from < 3) {
        await m.addColumn(recurringBills, recurringBills.retryCount);
      }
    },
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, 'pocket_ledger.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
