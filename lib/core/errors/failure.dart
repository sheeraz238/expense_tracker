/// Typed domain/application failures so raw exceptions never leak to UI.
sealed class Failure {
  const Failure(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => '$runtimeType($message)';
}

final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'No internet connection or request timed out.',
  ]);
}

final class ServerFailure extends Failure {
  const ServerFailure([
    super.message = 'The currency service is temporarily unavailable.',
    int? statusCode,
  ]) : super(statusCode: statusCode);
}

final class ClientFailure extends Failure {
  const ClientFailure([
    super.message = 'Could not fetch exchange rates for this request.',
    int? statusCode,
  ]) : super(statusCode: statusCode);
}

final class ConfigurationFailure extends Failure {
  const ConfigurationFailure([
    super.message = 'Currency API is not configured yet.',
  ]);
}

final class ParseFailure extends Failure {
  const ParseFailure([
    super.message = 'Received unexpected exchange rate data.',
  ]);
}

final class CacheFailure extends Failure {
  const CacheFailure([
    super.message = 'No cached exchange rates available offline.',
  ]);
}

/// Exception wrapper carrying a typed [Failure].
class FailureException implements Exception {
  const FailureException(this.failure);

  final Failure failure;

  @override
  String toString() => 'FailureException(${failure.message})';
}
