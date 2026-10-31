import 'package:flutter/foundation.dart';

/// Safe diagnostic logs for the MomEase confinement module.
/// Never include names, email addresses, credentials, payment references,
/// medical details, or full database identifiers in diagnostic messages.
class ConfinementLogger {
  ConfinementLogger._();

  static void info(String scope, String message) {
    if (kDebugMode) debugPrint('[CONFINEMENT][$scope][INFO] $message');
  }

  static void success(String scope, String message) {
    if (kDebugMode) debugPrint('[CONFINEMENT][$scope][SUCCESS] $message');
  }

  static void error(String scope, Object error, [StackTrace? trace]) {
    if (!kDebugMode) return;
    // Avoid printing exception.toString() as RPC errors could contain user data.
    debugPrint('[CONFINEMENT][$scope][ERROR] ${error.runtimeType}');
    if (trace != null) {
      final frames = trace.toString().split('\n').take(5).join('\n');
      debugPrint('[CONFINEMENT][$scope][TRACE] $frames');
    }
  }
}
