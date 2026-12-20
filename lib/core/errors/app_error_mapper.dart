import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'failure.dart';

/// Maps raw auth, storage, sync, and network exceptions into short,
/// user-facing messages.
///
/// Pure Dart (no Flutter imports). Raw exception details must never be
/// rendered directly in UI.
abstract final class AppErrorMapper {
  static const String genericMessage =
      'Something went wrong. Please try again.';
  static const String offlineMessage =
      'You appear to be offline or the connection timed out. '
      'Please try again when online.';

  static String userMessage(Object error) {
    if (error is FailureException) {
      return error.failure.message;
    }
    if (error is Failure) {
      return error.message;
    }
    if (error is PostgrestException) {
      return _forPostgrest(error);
    }
    if (error is StorageException) {
      return _forStorage(error);
    }
    if (error is AuthException) {
      return _forAuth(error);
    }
    if (error is TimeoutException ||
        error is SocketException ||
        error is HttpException ||
        error is HandshakeException ||
        error is TlsException) {
      return offlineMessage;
    }
    return genericMessage;
  }

  static String _forPostgrest(PostgrestException error) {
    final code = error.code?.trim() ?? '';
    final lower = error.message.toLowerCase();

    if (code == '42501' ||
        lower.contains('permission denied') ||
        lower.contains('row-level security')) {
      return 'You do not have permission to sync this change.';
    }
    if (code == 'PGRST301' ||
        code == 'PGRST302' ||
        (lower.contains('jwt') && lower.contains('expired'))) {
      return 'Your session has expired. Please sign in again.';
    }
    if (code == '23505' || lower.contains('duplicate key')) {
      return 'This item already exists in the cloud. Sync will retry.';
    }
    if (_looksLikeNetworkFailure(lower)) {
      return offlineMessage;
    }
    return 'Cloud sync could not complete right now. Please try again.';
  }

  static String _forStorage(StorageException error) {
    final status = error.statusCode?.trim() ?? '';
    final lower = '${error.message} ${error.error ?? ''}'.toLowerCase();

    if (status == '403' ||
        lower.contains('permission') ||
        lower.contains('unauthorized') ||
        lower.contains('row-level security')) {
      return 'You do not have permission to access receipt storage.';
    }
    if (status == '404' || lower.contains('not found')) {
      return 'Receipt file was not found in cloud storage.';
    }
    if (status == '429' || lower.contains('rate limit')) {
      return 'Too many upload attempts. Please wait a moment and try again.';
    }
    if (_looksLikeNetworkFailure(lower)) {
      return offlineMessage;
    }
    return 'Could not access receipt storage right now. Please try again.';
  }

  static String _forAuth(AuthException error) {
    final code = error.code?.trim().toLowerCase() ?? '';
    final status = error.statusCode?.trim() ?? '';
    final lower = error.message.toLowerCase();

    if (_looksLikeNetworkFailure(lower)) {
      return offlineMessage;
    }
    if (code == 'invalid_credentials' ||
        lower.contains('invalid login credentials') ||
        lower.contains('invalid credentials')) {
      return 'Incorrect email or password.';
    }
    if (code == 'email_not_confirmed' ||
        lower.contains('email not confirmed')) {
      return 'Please confirm your email address before signing in.';
    }
    if (code == 'user_already_exists' ||
        lower.contains('already registered') ||
        lower.contains('already exists')) {
      return 'An account with this email already exists. Try signing in.';
    }
    if (code == 'weak_password' ||
        lower.contains('weak password') ||
        lower.contains('password should be')) {
      return 'Password is too weak. Use at least 6 characters.';
    }
    if (status == '429' ||
        code.contains('rate_limit') ||
        lower.contains('rate limit') ||
        lower.contains('too many requests')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    return 'Authentication could not be completed. Please try again.';
  }

  static bool _looksLikeNetworkFailure(String lowerMessage) {
    return lowerMessage.contains('socket') ||
        lowerMessage.contains('network') ||
        lowerMessage.contains('timeout') ||
        lowerMessage.contains('timed out') ||
        lowerMessage.contains('failed host lookup') ||
        lowerMessage.contains('connection');
  }
}
