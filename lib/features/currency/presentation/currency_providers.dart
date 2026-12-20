import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/daos/exchange_rate_dao.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/network/dio_client.dart';
import '../../expenses/domain/expense_enums.dart';
import '../../settings/domain/user_preferences.dart';
import '../../settings/presentation/user_preferences_providers.dart';
import '../data/currency_remote_data_source.dart';
import '../data/currency_repository_impl.dart';
import '../domain/currency_repository.dart';
import '../domain/exchange_rates_snapshot.dart';

final dioProvider = Provider<Dio>((ref) {
  final dio = createDioClient();
  ref.onDispose(dio.close);
  return dio;
});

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

/// Whether compile-time currency API configuration is present.
final currencyApiConfiguredProvider = Provider<bool>(
  (ref) => AppConfig.isCurrencyApiConfigured,
);

/// Selected base currency for budgeting and Safe-to-Spend calculations.
///
/// Reads from persisted user preferences and reacts immediately to updates.
final baseCurrencyProvider = Provider<CurrencyCode>((ref) {
  final preferences = ref.watch(userPreferencesProvider).value;
  return preferences?.baseCurrency ?? UserPreferences.defaultBaseCurrency;
});

/// Latest exchange rates for the active [baseCurrencyProvider].
final exchangeRatesProvider = FutureProvider<ExchangeRatesSnapshot>((ref) {
  final baseCurrency = ref.watch(baseCurrencyProvider);
  final repository = ref.watch(currencyRepositoryProvider);
  return repository.getRates(baseCurrency: baseCurrency);
});
