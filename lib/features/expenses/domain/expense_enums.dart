/// Domain enums for PocketLedger expenses.
///
/// Pure Dart only — never import Flutter, Drift, Dio, or Supabase here.
enum ExpenseCategory {
  food,
  transport,
  bills,
  shopping,
  health,
  other;

  String get label => switch (this) {
    ExpenseCategory.food => 'Food',
    ExpenseCategory.transport => 'Transport',
    ExpenseCategory.bills => 'Bills',
    ExpenseCategory.shopping => 'Shopping',
    ExpenseCategory.health => 'Health',
    ExpenseCategory.other => 'Other',
  };
}

// ignore: constant_identifier_names
enum CurrencyCode {
  // ignore: constant_identifier_names
  USD,
  // ignore: constant_identifier_names
  EUR,
  // ignore: constant_identifier_names
  GBP,
  // ignore: constant_identifier_names
  PKR;

  /// ISO 4217 code string matching the database schema.
  String get code => name;

  /// Short display symbol for UI labels.
  String get symbol => switch (this) {
    CurrencyCode.USD => r'$',
    CurrencyCode.EUR => '€',
    CurrencyCode.GBP => '£',
    CurrencyCode.PKR => 'Rs ',
  };

  /// Number of minor decimal digits (all v1 currencies use 2).
  int get minorDecimals => 2;
}

enum SyncStatus {
  pending,
  synced,
  failed;

  String get label => switch (this) {
    SyncStatus.pending => 'Pending',
    SyncStatus.synced => 'Synced',
    SyncStatus.failed => 'Sync Issue',
  };
}
