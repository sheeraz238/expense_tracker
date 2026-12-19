import 'package:drift/drift.dart';

/// Stores UTC [DateTime] values as Unix epoch milliseconds (`INTEGER`) so
/// millisecond precision is preserved for Last-Write-Wins conflict resolution.
class UtcDateTimeMillisConverter extends TypeConverter<DateTime, int> {
  const UtcDateTimeMillisConverter();

  @override
  DateTime fromSql(int fromDb) {
    return DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);
  }

  @override
  int toSql(DateTime value) {
    return value.toUtc().millisecondsSinceEpoch;
  }
}

/// Local SQLite mirror of the `expenses` table defined in ARCHITECTURE.md.
@DataClassName('ExpenseRow')
class Expenses extends Table {
  TextColumn get id => text()();

  TextColumn get title => text()();

  /// Positive integer minor units (e.g., `$12.50 = 1250`).
  IntColumn get amountMinor => integer()();

  /// ISO 4217 code (`USD`, `EUR`, `GBP`, `PKR`).
  TextColumn get currencyCode => text()();

  /// Category key (`food`, `transport`, `bills`, `shopping`, `health`, `other`).
  TextColumn get category => text()();

  /// When the user spent the money (stored in UTC milliseconds).
  IntColumn get expenseDate =>
      integer().map(const UtcDateTimeMillisConverter())();

  /// Local device file path for receipt image (Drift only).
  TextColumn get receiptLocalPath => text().nullable()();

  /// Private cloud storage object path for receipt image.
  TextColumn get receiptRemotePath => text().nullable()();

  /// Optional warranty or return expiry date (stored in UTC milliseconds).
  IntColumn get warrantyExpiresAt =>
      integer().map(const UtcDateTimeMillisConverter()).nullable()();

  /// Soft-delete flag; rows are never hard-deleted prior to confirmed sync.
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  /// UTC timestamp used for Last-Write-Wins conflict resolution.
  IntColumn get updatedAt =>
      integer().map(const UtcDateTimeMillisConverter())();

  /// Local sync state (`pending`, `synced`, `failed`).
  TextColumn get syncStatus => text()();

  /// Retry backoff tracking counter (Drift only).
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local SQLite mirror of the `recurring_bills` table (Phase 5).
@DataClassName('RecurringBillRow')
class RecurringBills extends Table {
  TextColumn get id => text()();

  TextColumn get title => text()();

  /// Positive integer minor units (e.g., `$12.50 = 1250`).
  IntColumn get amountMinor => integer()();

  /// ISO 4217 code (`USD`, `EUR`, `GBP`, `PKR`).
  TextColumn get currencyCode => text()();

  /// Category key (`food`, `transport`, `bills`, `shopping`, `health`, `other`).
  TextColumn get category => text()();

  /// Preferred day of the month the bill is due (`1..31`).
  IntColumn get dueDayOfMonth => integer()();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  /// Soft-delete flag; rows are never hard-deleted prior to confirmed sync.
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  /// UTC timestamp used for Last-Write-Wins conflict resolution.
  IntColumn get updatedAt =>
      integer().map(const UtcDateTimeMillisConverter())();

  /// Local sync state (`pending`, `synced`, `failed`).
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Retry backoff tracking counter (Drift only).
  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Cached exchange-rate payloads for offline currency conversion (Phase 4).
@DataClassName('ExchangeRateRow')
class ExchangeRates extends Table {
  /// Base ISO 4217 currency code (e.g., `USD`).
  TextColumn get baseCurrency => text()();

  /// JSON-encoded map of currency codes to exchange rates.
  TextColumn get ratesJson => text()();

  /// UTC timestamp when rates were last fetched.
  IntColumn get lastFetchedAt =>
      integer().map(const UtcDateTimeMillisConverter())();

  @override
  Set<Column<Object>> get primaryKey => {baseCurrency};
}
