import 'package:dio/dio.dart';
import 'package:expense_tracker/core/errors/failure.dart';
import 'package:expense_tracker/core/network/dio_error_mapper.dart';
import 'package:expense_tracker/core/network/retry_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  setUpAll(() {
    registerFallbackValue(RequestOptions(path: '/test'));
  });

  group('RetryInterceptor', () {
    test('retries transient timeout error and resolves on success', () async {
      final dio = _MockDio();
      final recordedDelays = <Duration>[];
      final interceptor = RetryInterceptor(
        dio: dio,
        maxRetries: 2,
        baseDelay: const Duration(milliseconds: 100),
        delayFn: (delay) async => recordedDelays.add(delay),
      );

      final requestOptions = RequestOptions(path: '/rates/USD');
      final expectedResponse = Response<dynamic>(
        requestOptions: requestOptions,
        statusCode: 200,
        data: {
          'rates': {'PKR': 278.5},
        },
      );
      when(() => dio.fetch<dynamic>(any()))
          .thenAnswer((_) async => expectedResponse);

      final handler = ErrorInterceptorHandler();
      final error = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionTimeout,
      );

      await interceptor.onError(error, handler);

      expect(recordedDelays, [const Duration(milliseconds: 100)]);
      expect(requestOptions.extra[RetryInterceptor.retryCountExtraKey], 1);
      verify(() => dio.fetch<dynamic>(requestOptions)).called(1);
    });

    test('does not retry 4xx client errors', () {
      final requestOptions = RequestOptions(path: '/rates/USD');
      final error401 = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 401,
        ),
      );
      final error404 = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 404,
        ),
      );

      expect(RetryInterceptor.shouldRetry(error401), isFalse);
      expect(RetryInterceptor.shouldRetry(error404), isFalse);
    });

    test('retries 5xx server errors and transient network failures', () {
      final requestOptions = RequestOptions(path: '/rates/USD');
      final error503 = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 503,
        ),
      );
      final connectionError = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionError,
      );
      final cancelError = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.cancel,
      );

      expect(RetryInterceptor.shouldRetry(error503), isTrue);
      expect(RetryInterceptor.shouldRetry(connectionError), isTrue);
      expect(RetryInterceptor.shouldRetry(cancelError), isFalse);
    });
  });

  group('DioErrorMapper', () {
    test('maps timeout, 4xx, and 5xx into typed Failure subclasses', () {
      final options = RequestOptions(path: '/rates/USD');

      expect(
        DioErrorMapper.map(
          DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          ),
        ),
        isA<NetworkFailure>(),
      );

      expect(
        DioErrorMapper.map(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response<dynamic>(
              requestOptions: options,
              statusCode: 403,
            ),
          ),
        ),
        isA<ClientFailure>().having((f) => f.statusCode, 'statusCode', 403),
      );

      expect(
        DioErrorMapper.map(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response<dynamic>(
              requestOptions: options,
              statusCode: 502,
            ),
          ),
        ),
        isA<ServerFailure>().having((f) => f.statusCode, 'statusCode', 502),
      );
    });
  });
}
