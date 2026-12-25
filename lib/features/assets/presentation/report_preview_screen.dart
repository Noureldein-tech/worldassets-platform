import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:assets_management/core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/export/pdf_export_service.dart';
import '../../../core/services/export/excel_export_service.dart';
import '../../../core/utils/storage_helper.dart';

class ReportPreviewScreen extends StatefulWidget {
  final String title;
  final String format; // 'PDF', 'Excel', 'CSV'
  final List<String> headers;
  final List<List<dynamic>> rows;

  const ReportPreviewScreen({
    super.key,
    required this.title,
    required this.format,
    required this.headers,
    required this.rows,
  });

  @override
  State<ReportPreviewScreen> createState() => _ReportPreviewScreenState();
}

class _ReportPreviewScreenState extends State<ReportPreviewScreen> {
  bool _isSaving = false;

  String get _fileExtension {
    switch (widget.format) {
      case 'PDF':
        return 'pdf';
      case 'Excel':
        return 'xlsx';
      case 'CSV':
        return 'csv';
      default:
        return 'txt';
    }
  }

  String get _cleanFilename {
    final sanitized = widget.title.replaceAll(' ', '_');
    return '$sanitized.$_fileExtension';
  }

  Future<File?> _generateFile() async {
    final outputDir = await StorageHelper.getWorldAssetsDirectory();
    final sanitizedTitle = widget.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    File file;

    if (widget.format == 'PDF') {
      final pdfService = GetIt.instance<PdfExportService>();
      final stringRows = widget.rows.map((r) => r.map((c) => c.toString()).toList()).toList();
      file = await pdfService.generateBusinessReport(
        title: widget.title,
        headers: widget.headers,
        rows: stringRows,
      );
    } else if (widget.format == 'CSV') {
      final buffer = StringBuffer();
      buffer.writeln(widget.headers.map((h) => '"$h"').join(','));
      for (var row in widget.rows) {
        buffer.writeln(row.map((cell) => '"${cell.toString().replaceAll('"', '""')}"').join(','));
      }
      file = File('${outputDir.path}/report_$sanitizedTitle.csv');
      await file.writeAsString(buffer.toString());
    } else {
      // Excel
      final excelService = GetIt.instance<ExcelExportService>();
      file = await excelService.generateExcelReport(
        sheetName: widget.title,
        headers: widget.headers,
        rows: widget.rows,
      );
    }
    return file;
  }

  Future<void> _handleSave({required String actionType}) async {
    setState(() {
      _isSaving = true;
    });

    try {
      final file = await _generateFile();
      setState(() {
        _isSaving = false;
      });

      if (file != null && mounted) {
        _showSuccessSheet(file, actionType);
      }
    } catch (e) {
      setState(() {
        _isSaving = false;
      });
      if (mounted) {
        final localizations = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(localizations.translate('process_request_failed').replaceAll('{error}', e.toString())),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  void _showSuccessSheet(File file, String actionType) {
    final localizations = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF2E7D32),
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                actionType == 'Print' ? localizations.translate('document_ready_print') : localizations.translate('export_completed_success'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _cleanFilename,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                localizations.translate('saved_successfully_to_worldassets'),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: _buildSheetActionButton(
                      icon: Icons.open_in_new_rounded,
                      label: localizations.translate('open_file'),
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(localizations.translate('opening_file').replaceAll('{filename}', _cleanFilename))),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSheetActionButton(
                      icon: Icons.share_rounded,
                      label: localizations.translate('share'),
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(localizations.translate('sharing_file').replaceAll('{filename}', _cleanFilename))),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildSheetActionButton(
                      icon: Icons.folder_open_rounded,
                      label: localizations.translate('open_folder'),
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(localizations.translate('opening_directory'))),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSheetActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF2F4F7),
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE4E7EC)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 2),
            Text(
              localizations.translate('format_preview').replaceAll('{format}', widget.format),
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          if (_isSaving)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
                ),
              ),
            )
          else ...[
            if (widget.format == 'PDF')
              IconButton(
                icon: const Icon(Icons.print_rounded, color: AppColors.primary),
                tooltip: localizations.translate('print'),
                onPressed: () => _handleSave(actionType: 'Print'),
              ),
            IconButton(
              icon: const Icon(Icons.share_rounded, color: AppColors.primary),
              tooltip: localizations.translate('share'),
              onPressed: () => _handleSave(actionType: 'Share'),
            ),
            IconButton(
              icon: const Icon(Icons.download_rounded, color: AppColors.primary),
              tooltip: localizations.translate('download'),
              onPressed: () => _handleSave(actionType: 'Download'),
            ),
          ]
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Only one sheet exists, no tabs needed
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _buildPreviewContent(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildPreviewContent() {
    if (widget.format == 'PDF') {
      return _buildPdfPreview();
    } else if (widget.format == 'Excel') {
      return _buildSpreadsheetPreview(isExcel: true);
    } else {
      return _buildSpreadsheetPreview(isExcel: false);
    }
  }

  Widget _buildPdfPreview() {
    final localizations = AppLocalizations.of(context)!;
    final dateStr = DateTime.now().toLocal().toString().split('.')[0];
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // PDF Header Mockup
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF263238),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        localizations.translate('worldassets_mgmt_system'),
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  localizations.translate('report_date_label').replaceAll('{date}', dateStr),
                  style: const TextStyle(fontSize: 9, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: Colors.grey[300]),
            const SizedBox(height: 20),

            // Table
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(const Color(0xFF263238)),
                headingTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
                dataRowMinHeight: 32,
                dataRowMaxHeight: 40,
                horizontalMargin: 12,
                columnSpacing: 24,
                columns: widget.headers.map((h) => DataColumn(label: Text(h))).toList(),
                rows: widget.rows.map((row) {
                  return DataRow(
                    cells: row.map((cell) {
                      return DataCell(
                        Text(
                          cell?.toString() ?? '',
                          style: const TextStyle(fontSize: 10, color: Color(0xFF37474F)),
                        ),
                      );
                    }).toList(),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                localizations.translate('page_1_of_1'),
                style: TextStyle(fontSize: 10, color: Colors.grey[500]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpreadsheetPreview({required bool isExcel}) {
    final headers = widget.headers;
    List<List<dynamic>> rows = widget.rows;

    return Column(
      children: [
        // Table Column Letters A, B, C... (Spreadsheet styling)
        if (isExcel)
          Container(
            color: const Color(0xFFF9FAFB),
            height: 26,
            child: Row(
              children: [
                Container(
                  width: 32,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE4E7EC), width: 0.5),
                    color: const Color(0xFFF2F4F7),
                  ),
                ),
                ...List.generate(headers.length, (idx) {
                  final letter = String.fromCharCode(65 + (idx % 26));
                  return Expanded(
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE4E7EC), width: 0.5),
                        color: const Color(0xFFF2F4F7),
                      ),
                      child: Text(
                        letter,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row numbers
                  if (isExcel)
                    Column(
                      children: List.generate(rows.length + 1, (idx) {
                        return Container(
                          width: 32,
                          height: idx == 0 ? 38 : 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE4E7EC), width: 0.5),
                            color: const Color(0xFFF2F4F7),
                          ),
                          child: Text(
                            idx == 0 ? '' : '$idx',
                            style: TextStyle(fontSize: 9, color: Colors.grey[600], fontWeight: FontWeight.bold),
                          ),
                        );
                      }),
                    ),
                  // Table content
                  DataTable(
                    headingRowHeight: 38,
                    dataRowMinHeight: 36,
                    dataRowMaxHeight: 36,
                    horizontalMargin: 16,
                    columnSpacing: 24,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE4E7EC), width: 0.5),
                    ),
                    columns: headers.map((h) => DataColumn(
                      label: Text(
                        h,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    )).toList(),
                    rows: rows.map((row) {
                      return DataRow(
                        cells: row.map((cell) {
                          return DataCell(
                            Text(
                              cell?.toString() ?? '',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          );
                        }).toList(),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

}
