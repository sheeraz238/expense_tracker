import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/failure.dart';
import '../../../core/network/dio_error_mapper.dart';
import '../../expenses/domain/expense_enums.dart';
import '../domain/exchange_rates_snapshot.dart';

/// Fetches latest exchange rates over HTTP using [Dio] and [AppConfig].
class CurrencyRemoteDataSource {
  CurrencyRemoteDataSource({
    required this._dio,
    String? baseUrl,
    String? apiKey,
    DateTime Function()? clock,
  }) : _baseUrl = (baseUrl ?? AppConfig.currencyApiBaseUrl).trim(),
       _apiKey = (apiKey ?? AppConfig.currencyApiKey).trim(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  final Dio _dio;
  final String _baseUrl;
  final String _apiKey;
  final DateTime Function() _clock;

  /// Fetches rates relative to [baseCurrency].
  ///
  /// Supports JSON payloads containing either `"rates"` or `"conversion_rates"`
  /// maps. Throws [FailureException] on configuration, network, or parse errors.
  Future<ExchangeRatesSnapshot> fetchRates(CurrencyCode baseCurrency) async {
    if (_baseUrl.isEmpty) {
      throw const FailureException(ConfigurationFailure());
    }

    final endpoint = _buildEndpoint(baseCurrency);
    final queryParameters = _apiKey.isNotEmpty
        ? <String, dynamic>{'apikey': _apiKey}
        : null;

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        endpoint,
        queryParameters: queryParameters,
      );
      final body = response.data;
      if (body == null) {
        throw const FailureException(
          ParseFailure('Empty response from currency API.'),
        );
      }

      final rates = parseRatesMap(body, baseCurrency);
      return ExchangeRatesSnapshot(
        baseCurrency: baseCurrency,
        rates: rates,
        lastFetchedAt: _clock().toUtc(),
        isFromCache: false,
      );
    } on FailureException {
      rethrow;
    } on DioException catch (error) {
      throw FailureException(DioErrorMapper.map(error));
    } catch (_) {
      throw const FailureException(
        ParseFailure('Could not parse exchange rate response.'),
      );
    }
  }

  /// Parses `"rates"` or `"conversion_rates"` into a typed [CurrencyCode] map.
  static Map<CurrencyCode, double> parseRatesMap(
    Map<String, dynamic> payload,
    CurrencyCode baseCurrency,
  ) {
    final rawMap = payload['rates'] ?? payload['conversion_rates'];
    if (rawMap is! Map<String, dynamic>) {
      throw const FailureException(
        ParseFailure('Missing "rates" or "conversion_rates" map in response.'),
      );
    }

    final parsed = <CurrencyCode, double>{baseCurrency: 1.0};
    for (final code in CurrencyCode.values) {
      final rawValue = rawMap[code.code];
      if (rawValue is num && rawValue.isFinite && rawValue > 0) {
        parsed[code] = rawValue.toDouble();
      }
    }

    if (parsed.length < 2) {
      throw const FailureException(
        ParseFailure('Response did not include supported currency rates.'),
      );
    }

    return parsed;
  }

  String _buildEndpoint(CurrencyCode baseCurrency) {
    final normalizedBase = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    return '$normalizedBase/${baseCurrency.code}';
  }
}
