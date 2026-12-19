import 'dart:convert';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/exchange_rate_dao.dart';
import '../../../core/errors/failure.dart';
import '../../expenses/domain/expense_enums.dart';
import '../domain/currency_repository.dart';
import '../domain/exchange_rates_snapshot.dart';
import 'currency_remote_data_source.dart';

/// Cache-first [CurrencyRepository] backed by Drift's `ExchangeRates` table.
///
/// Strategy:
/// 1. Return cached rates immediately when fresh (within [cacheTtl]).
/// 2. Otherwise fetch remote rates and persist them to Drift.
/// 3. If remote fetch fails, fall back to stale cached rates (`isFromCache: true`).
/// 4. If no cache exists either, throw the typed [FailureException] without
///    inventing fake live rates.
class CurrencyRepositoryImpl implements CurrencyRepository {
  CurrencyRepositoryImpl({
    required this._exchangeRateDao,
    required this._remoteDataSource,
    this.cacheTtl = const Duration(hours: 12),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final ExchangeRateDao _exchangeRateDao;
  final CurrencyRemoteDataSource _remoteDataSource;
  final Duration cacheTtl;
  final DateTime Function() _clock;

  @override
  Future<ExchangeRatesSnapshot> getRates({
    required CurrencyCode baseCurrency,
    bool forceRefresh = false,
  }) async {
    final cached = await _readCache(baseCurrency);
    final nowUtc = _clock().toUtc();

    if (!forceRefresh && cached != null) {
      final age = nowUtc.difference(cached.lastFetchedAt.toUtc());
      if (age <= cacheTtl) {
        return cached;
      }
    }

    try {
      final remote = await _remoteDataSource.fetchRates(baseCurrency);
      await _writeCache(remote);
      return remote;
    } on FailureException {
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }

  Future<ExchangeRatesSnapshot?> _readCache(CurrencyCode baseCurrency) async {
    final row = await _exchangeRateDao.getExchangeRates(baseCurrency.code);
    if (row == null) {
      return null;
    }

    try {
      final decoded = jsonDecode(row.ratesJson);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final rates = <CurrencyCode, double>{baseCurrency: 1.0};
      for (final code in CurrencyCode.values) {
        final value = decoded[code.code];
        if (value is num && value.isFinite && value > 0) {
          rates[code] = value.toDouble();
        }
      }

      return ExchangeRatesSnapshot(
        baseCurrency: baseCurrency,
        rates: rates,
        lastFetchedAt: row.lastFetchedAt.toUtc(),
        isFromCache: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(ExchangeRatesSnapshot snapshot) {
    final jsonMap = <String, double>{
      for (final entry in snapshot.rates.entries) entry.key.code: entry.value,
    };

    return _exchangeRateDao.upsertExchangeRates(
      ExchangeRatesCompanion.insert(
        baseCurrency: snapshot.baseCurrency.code,
        ratesJson: jsonEncode(jsonMap),
        lastFetchedAt: snapshot.lastFetchedAt.toUtc(),
      ),
    );
  }
}
