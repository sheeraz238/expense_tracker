/// Minimal authenticated user identity used by the app.
class AuthUser {
  const AuthUser({required this.id, required this.email});

  final String id;
  final String email;
}

/// Result of creating an account with email and password.
class AuthSignUpResult {
  const AuthSignUpResult({
    required this.user,
    this.requiresEmailConfirmation = false,
  });

  final AuthUser user;

  /// True when Supabase created the user but no session yet because the
  /// project requires email confirmation before sign-in.
  final bool requiresEmailConfirmation;
}

/// Domain-level auth failure with a user-presentable message.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Auth contract. Pure Dart only; Supabase details stay in the data layer.
abstract interface class AuthRepository {
  AuthUser? get currentUser;

  /// Emits the current user immediately, then every auth state change.
  Stream<AuthUser?> get authStateChanges;

  Future<AuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  });

  Future<AuthSignUpResult> signUpWithEmailPassword({
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Offline/unconfigured auth implementation: always signed out.
class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> get authStateChanges => Stream<AuthUser?>.value(null);

  @override
  Future<AuthUser> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure('Cloud sync is not configured for this build.');
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailPassword({
    required String email,
    required String password,
  }) async {
    throw const AuthFailure('Cloud sync is not configured for this build.');
  }

  @override
  Future<void> signOut() async {}
}
