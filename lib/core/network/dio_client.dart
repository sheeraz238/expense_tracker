import 'package:dio/dio.dart';

import 'retry_interceptor.dart';

/// Creates a [Dio] instance configured with conservative timeouts and retry.
Dio createDioClient({
  BaseOptions? baseOptions,
  int maxRetries = 2,
  Duration baseDelay = const Duration(milliseconds: 250),
}) {
  final dio = Dio(
    baseOptions ??
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 10),
          headers: const {'Accept': 'application/json'},
        ),
  );

  dio.interceptors.add(
    RetryInterceptor(dio: dio, maxRetries: maxRetries, baseDelay: baseDelay),
  );

  return dio;
}
