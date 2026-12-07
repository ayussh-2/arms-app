import 'package:flutter/material.dart';
import '../core/services/app_logger.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/error_message_formatter.dart';

class ArmsSnackbar {
  /// Shows a success snackbar
  static void showSuccess(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.successText),
    );
  }

  /// Shows an error snackbar
  static void showError(
    BuildContext context,
    dynamic error, {
    StackTrace? stackTrace,
    String? contextMessage,
    bool recordError = true,
  }) {
    if (recordError) {
      AppLogger.logError(
        error,
        stackTrace: stackTrace ?? StackTrace.current,
        context: contextMessage,
      );
    }
    final message = ErrorMessageFormatter.format(error);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(message, maxLines: 4, overflow: TextOverflow.ellipsis),
        backgroundColor: AppColors.errorText,
        duration: const Duration(seconds: 8),
      ),
    );
  }

  /// Shows an info snackbar
  static void showInfo(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.onSurfaceVariant,
      ),
    );
  }

  /// Shows a warning snackbar
  static void showWarning(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            color: Color(0xFF78350F),
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFFFEF3C7),
      ),
    );
  }
}
