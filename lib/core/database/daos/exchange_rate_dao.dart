import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'exchange_rate_dao.g.dart';

/// Data Access Object for cached currency exchange rates (Phase 4).
@DriftAccessor(tables: [ExchangeRates])
class ExchangeRateDao extends DatabaseAccessor<AppDatabase>
    with _$ExchangeRateDaoMixin {
  ExchangeRateDao(super.attachedDatabase);

  /// Saves or replaces the cached exchange rates JSON for [entry.baseCurrency].
  Future<void> upsertExchangeRates(ExchangeRatesCompanion entry) {
    return into(exchangeRates).insertOnConflictUpdate(entry);
  }

  /// Returns cached exchange rates for [baseCurrency], or `null` if missing.
  Future<ExchangeRateRow?> getExchangeRates(String baseCurrency) {
    return (select(
      exchangeRates,
    )..where((tbl) => tbl.baseCurrency.equals(baseCurrency))).getSingleOrNull();
  }
}
