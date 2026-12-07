import 'package:arms/core/services/app_logger.dart';
import 'package:arms/core/utils/error_message_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ErrorMessageFormatter', () {
    test('shows a generic message for technical errors', () {
      expect(
        ErrorMessageFormatter.format(
          'Failed to load students: OperationException(GraphQLError(message: internal detail))',
        ),
        ErrorMessageFormatter.genericErrorMessage,
      );
      expect(
        ErrorMessageFormatter.format('Error deleting: backend detail'),
        ErrorMessageFormatter.genericErrorMessage,
      );
      expect(
        ErrorMessageFormatter.format('Exception: backend detail'),
        ErrorMessageFormatter.genericErrorMessage,
      );
      expect(
        ErrorMessageFormatter.format('Unauthorized'),
        ErrorMessageFormatter.genericErrorMessage,
      );
      expect(
        ErrorMessageFormatter.format(Exception('backend detail')),
        ErrorMessageFormatter.genericErrorMessage,
      );
    });

    test('preserves ordinary user-facing validation messages', () {
      expect(
        ErrorMessageFormatter.format('Please select a student first.'),
        'Please select a student first.',
      );
    });
  });

  group('AppLogger CSV export', () {
    test('quotes commas, quotes, and newlines in error log fields', () {
      final csv = AppLogger.buildCsv([
        const AppErrorLogEntry(
          timestamp: '2026-12-07T10:00:00.000',
          context: 'Save, attendance',
          error: 'Unexpected "response"\nfrom server',
          stackTrace: '#0 firstFrame\n#1 secondFrame',
        ),
      ]);

      expect(
        csv,
        '\uFEFF"timestamp","context","error","stack_trace"\r\n'
        '"2026-12-07T10:00:00.000","Save, attendance",'
        '"Unexpected ""response""\nfrom server",'
        '"#0 firstFrame\n#1 secondFrame"',
      );
    });

    test('prevents formula execution in exported CSV cells', () {
      final csv = AppLogger.buildCsv([
        const AppErrorLogEntry(
          timestamp: '2026-12-07T10:00:00.000',
          error: '=HYPERLINK("https://example.invalid")',
          stackTrace: '',
        ),
      ]);

      expect(csv, contains('"\'=HYPERLINK(""https://example.invalid"")"'));
    });
  });
}
