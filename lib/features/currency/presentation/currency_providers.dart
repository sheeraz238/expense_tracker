import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/daos/exchange_rate_dao.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/network/dio_client.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../expenses/presentation/expense_providers.dart';
import '../data/currency_remote_data_source.dart';
import '../data/currency_repository_impl.dart';
import '../domain/currency_repository.dart';
import '../domain/exchange_rates_snapshot.dart';

final dioProvider = Provider<Dio>((ref) {
  final dio = createDioClient();
  ref.onDispose(dio.close);
  return dio;
});

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityService(),
);

final exchangeRateDaoProvider = Provider<ExchangeRateDao>(
  (ref) => ref.watch(appDatabaseProvider).exchangeRateDao,
);

final currencyRemoteDataSourceProvider = Provider<CurrencyRemoteDataSource>(
  (ref) => CurrencyRemoteDataSource(dio: ref.watch(dioProvider)),
);

final currencyRepositoryProvider = Provider<CurrencyRepository>(
  (ref) => CurrencyRepositoryImpl(
    exchangeRateDao: ref.watch(exchangeRateDaoProvider),
    remoteDataSource: ref.watch(currencyRemoteDataSourceProvider),
  ),
);

/// Selected base currency for budgeting and Safe-to-Spend calculations.
final baseCurrencyProvider =
    NotifierProvider<BaseCurrencyController, CurrencyCode>(
      BaseCurrencyController.new,
    );

class BaseCurrencyController extends Notifier<CurrencyCode> {
  @override
  CurrencyCode build() => CurrencyCode.USD;

  void select(CurrencyCode code) {
    state = code;
  }
}

/// Latest exchange rates for the active [baseCurrencyProvider].
final exchangeRatesProvider = FutureProvider<ExchangeRatesSnapshot>((ref) {
  final baseCurrency = ref.watch(baseCurrencyProvider);
  final repository = ref.watch(currencyRepositoryProvider);
  return repository.getRates(baseCurrency: baseCurrency);
});
