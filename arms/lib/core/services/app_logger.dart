import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class AppErrorLogEntry {
  const AppErrorLogEntry({
    required this.timestamp,
    required this.error,
    required this.stackTrace,
    this.context,
  });

  final String timestamp;
  final String error;
  final String stackTrace;
  final String? context;

  Map<String, String?> toJson() => {
    'timestamp': timestamp,
    'context': context,
    'error': error,
    'stackTrace': stackTrace,
  };

  factory AppErrorLogEntry.fromJson(Map<String, dynamic> json) {
    final timestamp = json['timestamp'];
    final error = json['error'];
    final stackTrace = json['stackTrace'];
    if (timestamp is! String || error is! String || stackTrace is! String) {
      throw const FormatException('Invalid error log entry.');
    }

    return AppErrorLogEntry(
      timestamp: timestamp,
      context: json['context'] as String?,
      error: error,
      stackTrace: stackTrace,
    );
  }
}

/// Stores structured error records locally as JSON Lines for settings and export.
class AppLogger {
  AppLogger._();

  static const String _logFileName = 'app_error_logs.jsonl';
  static const String _legacyLogFileName = 'app_errors.log';
  static const int _maxFileSizeBytes = 2 * 1024 * 1024;
  static const int _retainedFileSizeBytes = _maxFileSizeBytes ~/ 2;

  static Future<File>? _logFileFuture;
  static Future<void> _writeQueue = Future<void>.value();

  static Future<File> get _file {
    return _logFileFuture ??= _initializeFile();
  }

  static Future<File> _initializeFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$_logFileName');
    await _migrateLegacyLogs(
      File('${directory.path}/$_legacyLogFileName'),
      file,
    );
    return file;
  }

  static Future<void> _migrateLegacyLogs(File legacyFile, File newFile) async {
    if (await newFile.exists() || !await legacyFile.exists()) return;

    final legacyContent = await legacyFile.readAsString();
    final entries = _parseLegacyEntries(
      legacyContent,
      (await legacyFile.stat()).modified.toIso8601String(),
    );
    if (entries.isEmpty) return;

    final content = entries.map((entry) => jsonEncode(entry.toJson())).join('\n');
    await newFile.writeAsString('$content\n', flush: true);
  }

  static List<AppErrorLogEntry> _parseLegacyEntries(
    String content,
    String fallbackTimestamp,
  ) {
    const recordStart = '=================== ERROR LOG ===================';
    const recordEnd = '=================================================';
    final entries = <AppErrorLogEntry>[];

    for (final section in content.split(recordStart).skip(1)) {
      final endIndex = section.indexOf(recordEnd);
      if (endIndex < 0) continue;

      final record = section.substring(0, endIndex).trim();
      final timestamp = _legacyField(record, 'TIMESTAMP') ?? fallbackTimestamp;
      final context = _legacyField(record, 'CONTEXT');
      final errorStart = record.indexOf('ERROR DETAILS: ');
      if (errorStart < 0) continue;

      final detailsStart = errorStart + 'ERROR DETAILS: '.length;
      final stackStart = record.indexOf('\nSTACKTRACE:\n', detailsStart);
      final error =
          stackStart < 0
              ? record.substring(detailsStart).trim()
              : record.substring(detailsStart, stackStart).trim();
      final stackTrace =
          stackStart < 0
              ? ''
              : record.substring(stackStart + '\nSTACKTRACE:\n'.length).trim();

      entries.add(
        AppErrorLogEntry(
          timestamp: timestamp,
          context: context,
          error: error,
          stackTrace: stackTrace,
        ),
      );
    }
    return entries;
  }

  static String? _legacyField(String record, String field) {
    final prefix = '$field:';
    for (final line in record.split('\n')) {
      if (line.startsWith(prefix)) {
        return line.substring(prefix.length).trim();
      }
    }
    return null;
  }

  static Future<void> logError(
    dynamic error, {
    StackTrace? stackTrace,
    String? context,
  }) {
    final entry = AppErrorLogEntry(
      timestamp: DateTime.now().toIso8601String(),
      context: context,
      error: error.toString(),
      stackTrace: (stackTrace ?? StackTrace.current).toString(),
    );

    _writeQueue = _writeQueue.then((_) => _appendEntry(entry));
    return _writeQueue;
  }

  static Future<void> _appendEntry(AppErrorLogEntry entry) async {
    try {
      final file = await _file;
      final record = '${jsonEncode(entry.toJson())}\n';
      if (await file.exists()) {
        final currentSize = (await file.stat()).size;
        if (currentSize + utf8.encode(record).length > _maxFileSizeBytes) {
          await _rotateLogFile(file);
        }
      }

      await file.writeAsString(record, mode: FileMode.append, flush: true);
    } catch (error, stackTrace) {
      debugPrint('[AppLogger] Failed to write error log: $error\n$stackTrace');
    }
  }

  static Future<void> _rotateLogFile(File file) async {
    try {
      final lines = await file.readAsLines();
      final retainedLines = <String>[];
      var retainedSize = 0;

      for (final line in lines.reversed) {
        final lineSize = utf8.encode(line).length + 1;
        if (retainedLines.isNotEmpty &&
            retainedSize + lineSize > _retainedFileSizeBytes) {
          break;
        }
        retainedLines.add(line);
        retainedSize += lineSize;
      }

      await file.writeAsString(
        '${retainedLines.reversed.join('\n')}\n',
        flush: true,
      );
    } catch (error, stackTrace) {
      debugPrint('[AppLogger] Failed to rotate error log: $error\n$stackTrace');
      await file.writeAsString('', flush: true);
    }
  }

  static Future<List<AppErrorLogEntry>> readLogEntries() async {
    await _writeQueue;
    final file = await _file;
    if (!await file.exists()) return [];

    final entries = <AppErrorLogEntry>[];
    for (final line in await file.readAsLines()) {
      if (line.trim().isEmpty) continue;
      try {
        final decoded = jsonDecode(line);
        if (decoded is Map<String, dynamic>) {
          entries.add(AppErrorLogEntry.fromJson(decoded));
        } else {
          debugPrint('[AppLogger] Skipped an invalid error log entry.');
        }
      } on FormatException catch (error) {
        debugPrint('[AppLogger] Skipped an invalid error log entry: $error');
      } on TypeError catch (error) {
        debugPrint('[AppLogger] Skipped an invalid error log entry: $error');
      }
    }
    return entries;
  }

  static Future<String> exportLogsAsCsv() async {
    return buildCsv(await readLogEntries());
  }

  @visibleForTesting
  static String buildCsv(List<AppErrorLogEntry> entries) {
    final rows = <List<String>>[
      ['timestamp', 'context', 'error', 'stack_trace'],
      ...entries.map(
        (entry) => [
          entry.timestamp,
          entry.context ?? '',
          entry.error,
          entry.stackTrace,
        ],
      ),
    ];
    return '\uFEFF${rows.map((row) => row.map(_csvCell).join(',')).join('\r\n')}';
  }

  static String _csvCell(String value) {
    final safeValue =
        RegExp(r'^\s*[=+\-@]').hasMatch(value) ? "'$value" : value;
    return '"${safeValue.replaceAll('"', '""')}"';
  }

  static Future<String> getLogFilePath() async => (await _file).path;

  static Future<String> readLogs() async {
    final entries = await readLogEntries();
    if (entries.isEmpty) return 'No error logs found.';
    return entries
        .map(
          (entry) =>
              '${entry.timestamp} ${entry.context ?? ''}\n${entry.error}\n${entry.stackTrace}',
        )
        .join('\n\n');
  }

  static Future<void> clearLogs() {
    _writeQueue = _writeQueue.then((_) async {
      final file = await _file;
      if (await file.exists()) {
        await file.delete();
      }
    });
    return _writeQueue;
  }
}
