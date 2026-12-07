import 'package:flutter/material.dart';
import '../services/app_logger.dart';
import '../../widgets/arms_snackbar.dart';
import 'error_message_formatter.dart';

/// Centralized utility for handling application errors.
/// Converts technical exceptions into a generic message and stores details locally.
class AppErrorHandler {
  AppErrorHandler._();

  /// Stores error details and returns the generic user-facing message.
  static String parseAndLogError(
    dynamic error, {
    StackTrace? stackTrace,
    String? contextMessage,
  }) {
    AppLogger.logError(
      error,
      stackTrace: stackTrace ?? StackTrace.current,
      context: contextMessage,
    );
    return ErrorMessageFormatter.genericErrorMessage;
  }

  /// Logs the technical error and displays a generic error snackbar.
  static void showErrorSnackbar(
    BuildContext context,
    dynamic error, {
    StackTrace? stackTrace,
    String? contextMessage,
  }) {
    final message = parseAndLogError(
      error,
      stackTrace: stackTrace,
      contextMessage: contextMessage,
    );
    if (context.mounted) {
      ArmsSnackbar.showError(
        context,
        message,
        recordError: false,
      );
    }
  }
}
