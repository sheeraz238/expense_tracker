import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../core/errors/app_error_mapper.dart';
import '../../../core/errors/error_logger.dart';
import '../domain/auth_repository.dart';

/// Supabase email/password auth implementation.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  AuthUser? get currentUser => _mapUser(_client.auth.currentUser);

  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield currentUser;
    yield* _client.auth.onAuthStateChange.map(
      (state) => _mapUser(state.session?.user),
    );
  }

  @override
  Future<AuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final user = _mapUser(response.user);
      if (user == null) {
        throw const AuthFailure('Sign in failed. Please try again.');
      }
      return user;
    } on AuthFailure {
      rethrow;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sign in failed', error, stackTrace);
      throw AuthFailure(AppErrorMapper.userMessage(error));
    }
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
      );
      final user = _mapUser(response.user);
      if (user == null) {
        throw const AuthFailure('Sign up failed. Please try again.');
      }
      return AuthSignUpResult(
        user: user,
        requiresEmailConfirmation: response.session == null,
      );
    } on AuthFailure {
      rethrow;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sign up failed', error, stackTrace);
      throw AuthFailure(AppErrorMapper.userMessage(error));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sign out failed', error, stackTrace);
      throw AuthFailure(AppErrorMapper.userMessage(error));
    }
  }

  static AuthUser? _mapUser(User? user) {
    if (user == null) {
      return null;
    }
    return AuthUser(id: user.id, email: user.email ?? '');
  }
}
