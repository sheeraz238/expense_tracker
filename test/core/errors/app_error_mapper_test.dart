import 'dart:async';
import 'dart:io';

import 'package:expense_tracker/core/errors/app_error_mapper.dart';
import 'package:expense_tracker/core/errors/failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('AppErrorMapper', () {
    test('maps PostgREST permission errors (42501) to a friendly message', () {
      const error = PostgrestException(
        message: 'permission denied for table expenses',
        code: '42501',
        details: '{"raw":"json"}',
      );

      final message = AppErrorMapper.userMessage(error);

      expect(message, 'You do not have permission to sync this change.');
      expect(message, isNot(contains('42501')));
      expect(message, isNot(contains('permission denied')));
      expect(message, isNot(contains('PostgrestException')));
      expect(message, isNot(contains('json')));
    });

    test('maps other PostgREST errors without leaking raw details', () {
      const error = PostgrestException(
        message: 'duplicate key value violates unique constraint',
        code: '23505',
      );

      final message = AppErrorMapper.userMessage(error);
      expect(
        message,
        'This item already exists in the cloud. Sync will retry.',
      );
      expect(message, isNot(contains('23505')));
    });

    test('maps storage permission and not-found errors', () {
      const permission = StorageException(
        'new row violates row-level security policy',
        statusCode: '403',
        error: 'Unauthorized',
      );
      const notFound = StorageException('Object not found', statusCode: '404');

      expect(
        AppErrorMapper.userMessage(permission),
        'You do not have permission to access receipt storage.',
      );
      expect(
        AppErrorMapper.userMessage(notFound),
        'Receipt file was not found in cloud storage.',
      );
    });

    test('maps auth invalid credentials and unconfirmed email', () {
      const invalidCredentials = AuthException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      );
      const emailNotConfirmed = AuthException(
        'Email not confirmed',
        statusCode: '400',
        code: 'email_not_confirmed',
      );

      expect(
        AppErrorMapper.userMessage(invalidCredentials),
        'Incorrect email or password.',
      );
      expect(
        AppErrorMapper.userMessage(emailNotConfirmed),
        'Please confirm your email address before signing in.',
      );
    });

    test('maps auth rate limits and weak passwords', () {
      const rateLimited = AuthException(
        'Too many requests',
        statusCode: '429',
        code: 'over_request_rate_limit',
      );
      const weakPassword = AuthException(
        'Password should be at least 6 characters.',
        statusCode: '422',
        code: 'weak_password',
      );

      expect(
        AppErrorMapper.userMessage(rateLimited),
        'Too many attempts. Please wait a moment and try again.',
      );
      expect(
        AppErrorMapper.userMessage(weakPassword),
        'Password is too weak. Use at least 6 characters.',
      );
    });

    test('maps socket and timeout errors to an offline message', () {
      final socket = const SocketException('Failed host lookup');
      final timeout = TimeoutException('slow request');
      final authNetwork = const AuthException(
        'SocketException: Connection failed',
      );

      expect(AppErrorMapper.userMessage(socket), AppErrorMapper.offlineMessage);
      expect(
        AppErrorMapper.userMessage(timeout),
        AppErrorMapper.offlineMessage,
      );
      expect(
        AppErrorMapper.userMessage(authNetwork),
        AppErrorMapper.offlineMessage,
      );
    });

    test('preserves typed failure messages and hides unknown exceptions', () {
      expect(
        AppErrorMapper.userMessage(
          const FailureException(NetworkFailure('You are offline.')),
        ),
        'You are offline.',
      );
      expect(
        AppErrorMapper.userMessage(
          Exception('Stack trace: SELECT * FROM secret_table'),
        ),
        AppErrorMapper.genericMessage,
      );
    });
  });
}
