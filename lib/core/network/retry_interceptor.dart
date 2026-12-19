import 'package:dio/dio.dart';

/// Retries transient network, timeout, and 5xx HTTP errors with short backoff.
///
/// Never retries 4xx client errors, cancellations, or certificate failures.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this._dio,
    this.maxRetries = 2,
    this.baseDelay = const Duration(milliseconds: 250),
    Future<void> Function(Duration)? delayFn,
  }) : _delayFn = delayFn ?? Future<void>.delayed;

  static const String retryCountExtraKey = '_retryCount';

  final Dio _dio;
  final int maxRetries;
  final Duration baseDelay;
  final Future<void> Function(Duration) _delayFn;

  /// Returns `true` when [error] is transient and safe to retry.
  static bool shouldRetry(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode != null && statusCode >= 400 && statusCode < 500) {
      return false;
    }

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout ||
      DioExceptionType.connectionError ||
      DioExceptionType.unknown => true,
      DioExceptionType.badResponse =>
        statusCode != null && statusCode >= 500 && statusCode < 600,
      DioExceptionType.cancel || DioExceptionType.badCertificate => false,
    };
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final attempt = (err.requestOptions.extra[retryCountExtraKey] as int?) ?? 0;

    if (attempt >= maxRetries || !shouldRetry(err)) {
      handler.next(err);
      return;
    }

    final delay = baseDelay * (1 << attempt);
    await _delayFn(delay);

    final options = err.requestOptions;
    options.extra[retryCountExtraKey] = attempt + 1;

    try {
      final response = await _dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
