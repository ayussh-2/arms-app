import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/services/app_logger.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_spacing.dart';
import '../core/utils/app_error_handler.dart';
import '../widgets/arms_snackbar.dart';
import '../widgets/arms_top_app_bar.dart';
import '../core/services/ota_update_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _appVersion = 'Loading...';
  int? _errorLogCount;
  bool _isExportingLogs = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAppVersion();
      _loadErrorLogCount();
    });
  }

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          _appVersion = "${packageInfo.version} (${packageInfo.buildNumber})";
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _appVersion = 'Unknown';
        });
      }
    }
  }

  Future<void> _loadErrorLogCount() async {
    try {
      final entries = await AppLogger.readLogEntries();
      if (mounted) {
        setState(() {
          _errorLogCount = entries.length;
        });
      }
    } catch (error, stackTrace) {
      if (mounted) {
        ArmsSnackbar.showError(
          context,
          error,
          stackTrace: stackTrace,
          contextMessage: 'Read local error logs',
        );
      }
    }
  }

  Future<void> _showErrorLogs() async {
    late final List<AppErrorLogEntry> entries;
    try {
      entries = await AppLogger.readLogEntries();
    } catch (error, stackTrace) {
      if (mounted) {
        ArmsSnackbar.showError(
          context,
          error,
          stackTrace: stackTrace,
          contextMessage: 'Read local error logs',
        );
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _errorLogCount = entries.length;
    });

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder:
          (sheetContext) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder:
                (context, scrollController) => SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Error logs (${entries.length})',
                                style: AppTextStyles.headerSmall,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Close',
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child:
                            entries.isEmpty
                                ? const Center(
                                  child: Text('No errors have been recorded.'),
                                )
                                : ListView.builder(
                                  controller: scrollController,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: entries.length,
                                  itemBuilder: (context, index) {
                                    final entry =
                                        entries[entries.length - index - 1];
                                    return _buildErrorLogCard(entry);
                                  },
                                ),
                      ),
                    ],
                  ),
                ),
          ),
    );
  }

  Widget _buildErrorLogCard(AppErrorLogEntry entry) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.timestamp,
              style: AppTextStyles.labelXs.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (entry.context != null && entry.context!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                entry.context!,
                style: AppTextStyles.labelXs.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            SelectableText(
              entry.error,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.errorText,
              ),
            ),
            const SizedBox(height: 12),
            Text('Stack trace', style: AppTextStyles.labelXsUppercase),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: SingleChildScrollView(
                child: SelectableText(
                  entry.stackTrace,
                  style: AppTextStyles.labelXs.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportErrorLogs() async {
    if (_isExportingLogs) return;
    setState(() {
      _isExportingLogs = true;
    });

    try {
      final csv = await AppLogger.exportLogsAsCsv();
      if (!mounted) return;

      final savedFile = await FilePicker.saveFile(
        dialogTitle: 'Export Error Logs',
        fileName: 'arms_error_logs.csv',
        bytes: Uint8List.fromList(utf8.encode(csv)),
      );
      if (!mounted || savedFile == null || savedFile.isEmpty) return;

      ArmsSnackbar.showSuccess(context, 'Error logs exported.');
    } catch (error, stackTrace) {
      if (mounted) {
        AppErrorHandler.showErrorSnackbar(
          context,
          error,
          stackTrace: stackTrace,
          contextMessage: 'Export local error logs',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExportingLogs = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const ArmsTopAppBar(title: 'Settings'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.marginPage,
          vertical: AppSpacing.stackLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'App Information',
              style: AppTextStyles.labelXsUppercase.copyWith(
                fontSize: 11,
                color: AppColors.onSurfaceVariant.withValues(alpha: 0.6),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.stackSm),
            Material(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.roundSixteen),
                side: const BorderSide(color: AppColors.outlineLight),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    title: Text(
                      'Version',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMain,
                      ),
                    ),
                    trailing: Text(
                      _appVersion,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.outlineLight),
                  ListTile(
                    title: Text(
                      'Check for Updates',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMain,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onTap: () {
                      OtaUpdateService.checkForUpdates(
                        context,
                        showFeedback: true,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.stackLg),
            Text(
              'Diagnostics',
              style: AppTextStyles.labelXsUppercase.copyWith(
                fontSize: 11,
                color: AppColors.onSurfaceVariant.withValues(alpha: 0.6),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.stackSm),
            Material(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.roundSixteen),
                side: const BorderSide(color: AppColors.outlineLight),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.receipt_long_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Error logs',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMain,
                      ),
                    ),
                    subtitle: Text(
                      _errorLogCount == null
                          ? 'Loading local logs...'
                          : '$_errorLogCount records stored on this device',
                      style: AppTextStyles.labelXs.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onTap: _showErrorLogs,
                  ),
                  const Divider(height: 1, color: AppColors.outlineLight),
                  ListTile(
                    leading: const Icon(
                      Icons.download_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Export logs as CSV',
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMain,
                      ),
                    ),
                    subtitle: Text(
                      'Includes error messages and stack traces',
                      style: AppTextStyles.labelXs.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing:
                        _isExportingLogs
                            ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                    onTap: _isExportingLogs ? null : _exportErrorLogs,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
