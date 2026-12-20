import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_error_mapper.dart';
import '../../../core/errors/error_logger.dart';
import '../data/supabase_auth_repository.dart';
import '../domain/auth_repository.dart';

/// Compile-time Supabase configuration flag, overridable in tests.
final isSupabaseConfiguredProvider = Provider<bool>(
  (ref) => AppConfig.isSupabaseConfigured,
);

/// Auth repository; returns an offline stub unless Supabase is configured.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (!ref.watch(isSupabaseConfiguredProvider)) {
    return const UnconfiguredAuthRepository();
  }
  return SupabaseAuthRepository(Supabase.instance.client);
});

/// Current authenticated user, or `null` when signed out.
final authUserProvider = StreamProvider<AuthUser?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

class AuthUiState {
  const AuthUiState({
    this.isLoading = false,
    this.errorMessage,
    this.infoMessage,
  });

  final bool isLoading;
  final String? errorMessage;
  final String? infoMessage;
}

/// Handles email/password sign-in, sign-up, and sign-out UI state.
final authControllerProvider = NotifierProvider<AuthController, AuthUiState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthUiState> {
  @override
  AuthUiState build() => const AuthUiState();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<bool> signIn({required String email, required String password}) async {
    final validationError = _validateCredentials(email, password);
    if (validationError != null) {
      state = AuthUiState(errorMessage: validationError);
      return false;
    }

    state = const AuthUiState(isLoading: true);
    try {
      await _repository.signInWithEmailPassword(
        email: email.trim(),
        password: password,
      );
      state = const AuthUiState(infoMessage: 'Signed in successfully.');
      return true;
    } on AuthFailure catch (error) {
      state = AuthUiState(errorMessage: error.message);
      return false;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sign in failed', error, stackTrace);
      state = AuthUiState(errorMessage: AppErrorMapper.userMessage(error));
      return false;
    }
  }

  Future<bool> signUp({required String email, required String password}) async {
    final validationError = _validateCredentials(email, password);
    if (validationError != null) {
      state = AuthUiState(errorMessage: validationError);
      return false;
    }

    state = const AuthUiState(isLoading: true);
    try {
      final result = await _repository.signUpWithEmailPassword(
        email: email.trim(),
        password: password,
      );
      state = AuthUiState(
        infoMessage: result.requiresEmailConfirmation
            ? 'Account created. Check your email to confirm, then sign in.'
            : 'Account created and signed in.',
      );
      return true;
    } on AuthFailure catch (error) {
      state = AuthUiState(errorMessage: error.message);
      return false;
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sign up failed', error, stackTrace);
      state = AuthUiState(errorMessage: AppErrorMapper.userMessage(error));
      return false;
    }
  }

  Future<void> signOut() async {
    if (state.isLoading) {
      return;
    }
    state = const AuthUiState(isLoading: true);
    try {
      await _repository.signOut();
      state = const AuthUiState(infoMessage: 'Signed out.');
    } on AuthFailure catch (error) {
      state = AuthUiState(errorMessage: error.message);
    } catch (error, stackTrace) {
      ErrorLogger.logTechnical('Sign out failed', error, stackTrace);
      state = AuthUiState(errorMessage: AppErrorMapper.userMessage(error));
    }
  }

  void clearMessages() {
    if (state.errorMessage != null ||
        state.infoMessage != null ||
        state.isLoading) {
      state = const AuthUiState();
    }
  }

  static String? _validateCredentials(String email, String password) {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      return 'Enter a valid email address.';
    }
    if (password.isEmpty) {
      return 'Enter your password.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }
}
