import 'package:flutter/foundation.dart';

/// Debug-only technical error logger.
///
/// Raw exception details are never shown in UI; they are printed via
/// [debugPrint] only in debug builds to keep release logs clean.
abstract final class ErrorLogger {
  static void logTechnical(
    String context,
    Object error, [
    StackTrace? stackTrace,
  ]) {
    if (!kDebugMode) {
      return;
    }
    debugPrint('[$context] $error');
    if (stackTrace != null) {
      debugPrint(stackTrace.toString());
    }
  }
}
