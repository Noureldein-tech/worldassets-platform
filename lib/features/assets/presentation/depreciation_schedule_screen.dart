import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/export/pdf_export_service.dart';
import '../../../core/services/export/excel_export_service.dart';
import '../../../injection_container.dart';
import '../domain/entities/asset_entity.dart';
import '../domain/entities/change_estimate_entity.dart';
import '../domain/entities/impairment_entity.dart';
import '../domain/entities/usage_log_entity.dart';
import '../domain/utils/depreciation_engine.dart';

class DepreciationScheduleScreen extends StatelessWidget {
  final AssetEntity asset;
  final List<ChangeEstimateEntity> changeEstimates;
  final List<ImpairmentEntity> impairments;
  final List<UsageLogEntity> usageLogs;

  const DepreciationScheduleScreen({
    super.key,
    required this.asset,
    required this.changeEstimates,
    required this.impairments,
    required this.usageLogs,
  });

  String _formatCurrency(double value) {
    return asset.formatCurrency(value, decimals: 2);
  }

  Future<void> _exportPdf(BuildContext context, List<DepreciationPeriodLog> schedule) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final pdfService = sl<PdfExportService>();
      final items = schedule.map((log) => {
        'assetCode': log.period,
        'assetName': asset.name,
        'category': asset.category,
        'amount': asset.formatCurrency(log.monthlyDepreciation, decimals: 2),
        'nbv': asset.formatCurrency(log.netBookValue, decimals: 2),
      }).toList();

      final file = await pdfService.generateDepreciationReport(
        periodName: asset.assetCode,
        items: items,
      );

      messenger.showSnackBar(
        SnackBar(content: Text('PDF Report exported to: ${file.path}')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to export PDF: $e')),
      );
    }
  }

  Future<void> _exportExcel(BuildContext context, List<DepreciationPeriodLog> schedule) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final excelService = sl<ExcelExportService>();
      final items = schedule.map((log) => {
        'assetCode': asset.assetCode,
        'assetName': '${asset.name} (${log.period})',
        'category': asset.category,
        'cost': log.monthlyDepreciation.toString(),
        'salvage': log.netBookValue.toString(),
        'currency': asset.currency,
        'inServiceDate': log.period,
        'location': 'Primary Workspace',
        'status': asset.status,
      }).toList();

      final file = await excelService.generateAssetsLedger(assets: items);

      messenger.showSnackBar(
        SnackBar(content: Text('Excel Ledger exported to: ${file.path}')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to export Excel: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

    final schedule = DepreciationEngine.calculateSchedule(
      asset: asset,
      changeEstimates: changeEstimates,
      impairments: impairments,
      usageLogs: usageLogs,
      capitalizationThreshold: threshold,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.primary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Depreciation Schedule'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.primary.withValues(alpha: 0.15),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  color: const Color(0xFFF9FAFB),
                ),
                child: Column(
                  children: [
                    _InfoRow(label: 'Asset Name', value: asset.name),
                    const SizedBox(height: 8),
                    _InfoRow(label: 'Asset Code', value: asset.assetCode),
                    const SizedBox(height: 8),
                    _InfoRow(label: 'Method / Class', value: asset.depreciationMethod),
                    const SizedBox(height: 8),
                    _InfoRow(label: 'Original Cost', value: _formatCurrency(asset.cost)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: schedule.isEmpty
                  ? const Center(
                      child: Text(
                        'No schedule logs calculated for this asset.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView(
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFFECEFF1)),
                            columnSpacing: 24,
                            columns: const [
                              DataColumn(label: Text('Period', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Monthly Dep.', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Accum. Dep.', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Net Book Value', style: TextStyle(fontWeight: FontWeight.bold))),
                            ],
                            rows: schedule.map((log) {
                              return DataRow(
                                cells: [
                                  DataCell(Text(log.period)),
                                  DataCell(Text(_formatCurrency(log.monthlyDepreciation))),
                                  DataCell(Text(_formatCurrency(log.accumulatedDepreciation))),
                                  DataCell(Text(
                                    _formatCurrency(log.netBookValue),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                                  )),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
            ),
            if (schedule.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _exportPdf(context, schedule),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('Export PDF'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _exportExcel(context, schedule),
                        icon: const Icon(Icons.grid_on_outlined),
                        label: const Text('Export Excel'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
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

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary, fontSize: 14),
          ),
        ),
      ],
    );
  }
}
