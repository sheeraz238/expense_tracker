import 'dart:convert';

import 'package:drift/native.dart';
import 'package:expense_tracker/core/database/app_database.dart';
import 'package:expense_tracker/core/errors/failure.dart';
import 'package:expense_tracker/features/currency/data/currency_remote_data_source.dart';
import 'package:expense_tracker/features/currency/data/currency_repository_impl.dart';
import 'package:expense_tracker/features/currency/domain/exchange_rates_snapshot.dart';
import 'package:expense_tracker/features/expenses/domain/expense_enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCurrencyRemoteDataSource extends Mock
    implements CurrencyRemoteDataSource {}

void main() {
  late AppDatabase db;
  late _MockCurrencyRemoteDataSource remote;
  late DateTime nowUtc;
  late CurrencyRepositoryImpl repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    remote = _MockCurrencyRemoteDataSource();
    nowUtc = DateTime.utc(2026, 12, 19, 12, 0);
    repository = CurrencyRepositoryImpl(
      exchangeRateDao: db.exchangeRateDao,
      remoteDataSource: remote,
      cacheTtl: const Duration(hours: 12),
      clock: () => nowUtc,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedCache({required DateTime fetchedAt, double pkr = 278.0}) {
    return db.exchangeRateDao.upsertExchangeRates(
      ExchangeRatesCompanion.insert(
        baseCurrency: 'USD',
        ratesJson: jsonEncode({
          'USD': 1.0,
          'EUR': 0.92,
          'GBP': 0.79,
          'PKR': pkr,
        }),
        lastFetchedAt: fetchedAt,
      ),
    );
  }

  test('returns fresh cache without calling remote data source', () async {
    await seedCache(fetchedAt: nowUtc.subtract(const Duration(hours: 2)));

    final result = await repository.getRates(baseCurrency: CurrencyCode.USD);

    expect(result.isFromCache, isTrue);
    expect(result.rateFor(CurrencyCode.PKR), 278.0);
    verifyNever(() => remote.fetchRates(CurrencyCode.USD));
  });

  test('fetches remote when cache is stale and persists to Drift', () async {
    await seedCache(
      fetchedAt: nowUtc.subtract(const Duration(hours: 24)),
      pkr: 275.0,
    );

    final remoteSnapshot = ExchangeRatesSnapshot(
      baseCurrency: CurrencyCode.USD,
      rates: const {
        CurrencyCode.USD: 1.0,
        CurrencyCode.EUR: 0.91,
        CurrencyCode.GBP: 0.78,
        CurrencyCode.PKR: 280.5,
      },
      lastFetchedAt: nowUtc,
      isFromCache: false,
    );
    when(() => remote.fetchRates(CurrencyCode.USD))
        .thenAnswer((_) async => remoteSnapshot);

    final result = await repository.getRates(baseCurrency: CurrencyCode.USD);

    expect(result.isFromCache, isFalse);
    expect(result.rateFor(CurrencyCode.PKR), 280.5);
    verify(() => remote.fetchRates(CurrencyCode.USD)).called(1);

    final cachedRow = await db.exchangeRateDao.getExchangeRates('USD');
    expect(cachedRow, isNotNull);
    expect(jsonDecode(cachedRow!.ratesJson)['PKR'], 280.5);
  });

  test('falls back to stale cache when remote fetch fails', () async {
    await seedCache(
      fetchedAt: nowUtc.subtract(const Duration(hours: 48)),
      pkr: 277.25,
    );
    when(() => remote.fetchRates(CurrencyCode.USD))
        .thenThrow(const FailureException(NetworkFailure()));

    final result = await repository.getRates(baseCurrency: CurrencyCode.USD);

    expect(result.isFromCache, isTrue);
    expect(result.rateFor(CurrencyCode.PKR), 277.25);
  });

  test('rethrows FailureException when offline and no cache exists', () async {
    when(() => remote.fetchRates(CurrencyCode.USD))
        .thenThrow(const FailureException(ConfigurationFailure()));

    await expectLater(
      repository.getRates(baseCurrency: CurrencyCode.USD),
      throwsA(
        isA<FailureException>().having(
          (e) => e.failure,
          'failure',
          isA<ConfigurationFailure>(),
        ),
      ),
    );
  });
}
