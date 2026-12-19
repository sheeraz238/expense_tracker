import 'package:dio/dio.dart';

import '../errors/failure.dart';

/// Maps [DioException] instances into user-safe typed [Failure] objects.
abstract final class DioErrorMapper {
  static Failure map(DioException error) {
    final statusCode = error.response?.statusCode;

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout => const NetworkFailure(
        'Request timed out. Showing cached rates if available.',
      ),
      DioExceptionType.connectionError => const NetworkFailure(
        'You appear to be offline. Showing cached rates if available.',
      ),
      DioExceptionType.badCertificate => const NetworkFailure(
        'Could not establish a secure connection to the currency service.',
      ),
      DioExceptionType.cancel => const NetworkFailure(
        'Exchange rate request was cancelled.',
      ),
      DioExceptionType.badResponse => _mapStatusCode(statusCode),
      DioExceptionType.unknown =>
        statusCode != null
            ? _mapStatusCode(statusCode)
            : const NetworkFailure(
                'Unable to reach the currency service right now.',
              ),
    };
  }

  static Failure _mapStatusCode(int? statusCode) {
    if (statusCode != null && statusCode >= 400 && statusCode < 500) {
      return ClientFailure(
        'Currency request rejected (HTTP $statusCode).',
        statusCode,
      );
    }
    if (statusCode != null && statusCode >= 500) {
      return ServerFailure(
        'Currency service error (HTTP $statusCode).',
        statusCode,
      );
    }
    return ServerFailure(
      'Unexpected response from currency service.',
      statusCode,
    );
  }
}
