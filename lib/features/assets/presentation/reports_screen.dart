import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:get_it/get_it.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../domain/entities/asset_entity.dart';
import '../domain/entities/change_estimate_entity.dart';
import '../domain/entities/impairment_entity.dart';
import '../domain/entities/usage_log_entity.dart';
import '../domain/entities/maintenance_entity.dart';
import '../domain/entities/audit_log_entity.dart';
import '../domain/repositories/assets_repository.dart';
import '../domain/utils/depreciation_engine.dart';
import 'report_preview_screen.dart';
import '../../../core/localization/app_localizations.dart';

class AssetReportBundle {
  final AssetEntity asset;
  final List<ChangeEstimateEntity> changeEstimates;
  final List<ImpairmentEntity> impairments;
  final List<UsageLogEntity> usageLogs;
  final List<MaintenanceEntity> maintenanceRecords;
  final List<AuditLogEntity> auditLogs;

  AssetReportBundle({
    required this.asset,
    required this.changeEstimates,
    required this.impairments,
    required this.usageLogs,
    required this.maintenanceRecords,
    required this.auditLogs,
  });
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  List<AssetReportBundle> _allBundles = [];

  // Filters
  String _timeFilter = 'This Month'; // 'This Week', 'This Month', 'This Quarter', 'This Year'

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {

      // Load assets
      final repository = GetIt.instance<AssetsRepository>();
      final assetsResult = await repository.getAssets();

      await assetsResult.fold(
        (failure) async {
          if (mounted) {
            setState(() {
              _errorMessage = failure.message;
              _isLoading = false;
            });
          }
        },
        (assets) async {
          final futures = assets.map((asset) async {
            final ceResult = await repository.getChangeEstimates(asset.id);
            final impResult = await repository.getImpairments(asset.id);
            final usageResult = await repository.getUsageLogs(asset.id);
            final maintResult = await repository.getMaintenanceRecords(asset.assetCode);
            final auditResult = await repository.getAuditLogs(asset.id);

            final ce = ceResult.getOrElse(() => []);
            final imp = impResult.getOrElse(() => []);
            final usage = usageResult.getOrElse(() => []);
            final maint = maintResult.getOrElse(() => []);
            final audits = auditResult.getOrElse(() => []);

            return AssetReportBundle(
              asset: asset,
              changeEstimates: ce,
              impairments: imp,
              usageLogs: usage,
              maintenanceRecords: maint,
              auditLogs: audits,
            );
          }).toList();

          final bundles = await Future.wait(futures);

          if (mounted) {
            setState(() {
              _allBundles = bundles;
              _isLoading = false;
            });
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  // Time-based filtering logic
  bool _isWithinPeriod(String dateStr) {
    try {
      final date = DepreciationEngine.parseDate(dateStr);
      final now = DateTime.now();
      final difference = now.difference(date).inDays;

      switch (_timeFilter) {
        case 'This Week':
          return difference <= 7;
        case 'This Month':
          return difference <= 30;
        case 'This Quarter':
          return difference <= 90;
        case 'This Year':
          return difference <= 365;
        default:
          return true;
      }
    } catch (_) {
      return false;
    }
  }

  List<AssetReportBundle> _getFilteredBundles() {
    return _allBundles.where((b) {
      return _isWithinPeriod(b.asset.acquiredAt);
    }).toList();
  }

  List<MaintenanceEntity> _getFilteredMaintenance() {
    final List<MaintenanceEntity> list = [];
    for (var b in _allBundles) {
      for (var m in b.maintenanceRecords) {
        if (_isWithinPeriod(m.maintenanceDate)) {
          list.add(m);
        }
      }
    }
    return list;
  }

  String _formatNumber(double val) {
    final valueStr = val.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return valueStr.replaceAllMapped(reg, (Match m) => '${m[1]},');
  }

  // 1. Assets Report Export (Fixed Asset Register)
  Future<void> _exportAssetsReport(String type, double threshold) async {
    final filtered = _getFilteredBundles();
    final headers = ['Asset Code', 'Name', 'Category', 'Acquisition Date', 'Cost', 'Status'];
    final rows = filtered.map((b) => [
      b.asset.assetCode,
      b.asset.name,
      b.asset.category,
      b.asset.acquiredAt,
      b.asset.formatCurrency(b.asset.cost),
      b.asset.status,
    ]).toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportPreviewScreen(
          title: 'Assets Report',
          format: type,
          headers: headers,
          rows: rows,
        ),
      ),
    );
  }

  // 2. Maintenance Report Export
  Future<void> _exportMaintenanceReport(String type) async {
    final maintList = _getFilteredMaintenance();
    final headers = ['Asset Code', 'Maintenance Date', 'Technician ID', 'Details', 'Cost'];
    final rows = maintList.map((m) {
      final matchedBundle = _allBundles.where((b) => b.asset.assetCode == m.assetCode).firstOrNull;
      final currencyLabel = matchedBundle?.asset.currency ?? 'EGP';
      return [
        m.assetCode,
        m.maintenanceDate,
        m.technicianId,
        m.details,
        '$currencyLabel ${_formatNumber(m.cost)}',
      ];
    }).toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportPreviewScreen(
          title: 'Maintenance Report',
          format: type,
          headers: headers,
          rows: rows,
        ),
      ),
    );
  }

  // 3. Financial Report Export (Depreciation Ledger)
  Future<void> _exportFinancialReport(String type, double threshold) async {
    final filtered = _getFilteredBundles();
    final headers = ['Asset Code', 'Name', 'Original Cost', 'Accum. Dep.', 'Net Book Value', 'Method'];
    final rows = filtered.map((b) {
      final accum = DepreciationEngine.calculateAccumulatedDepreciation(
        asset: b.asset,
        changeEstimates: b.changeEstimates,
        impairments: b.impairments,
        usageLogs: b.usageLogs,
        capitalizationThreshold: threshold,
      );
      return [
        b.asset.assetCode,
        b.asset.name,
        b.asset.formatCurrency(b.asset.cost),
        b.asset.formatCurrency(accum),
        b.asset.formatCurrency(b.asset.cost - accum),
        b.asset.depreciationMethod,
      ];
    }).toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportPreviewScreen(
          title: 'Financial Report',
          format: type,
          headers: headers,
          rows: rows,
        ),
      ),
    );
  }

  Future<void> _exportStructuredReport(String reportName, double threshold, String type) async {
    final filtered = _allBundles; // Full historical registry for Structured Ledgers
    List<String> headers = [];
    List<List<dynamic>> rows = [];

    switch (reportName) {
      case 'Fixed Asset Register':
        headers = ['Asset Code', 'Name', 'Category', 'Acquired At', 'Cost', 'Status'];
        rows = filtered.map((b) => [
          b.asset.assetCode,
          b.asset.name,
          b.asset.category,
          b.asset.acquiredAt,
          b.asset.formatCurrency(b.asset.cost),
          b.asset.status,
        ]).toList();
        break;
      case 'Depreciation Schedule':
        headers = ['Asset Code', 'Name', 'Cost', 'Accum. Dep.', 'Net Book Value', 'Method'];
        rows = filtered.map((b) {
          final accum = DepreciationEngine.calculateAccumulatedDepreciation(
            asset: b.asset,
            changeEstimates: b.changeEstimates,
            impairments: b.impairments,
            usageLogs: b.usageLogs,
            capitalizationThreshold: threshold,
          );
          return [
            b.asset.assetCode,
            b.asset.name,
            b.asset.formatCurrency(b.asset.cost),
            b.asset.formatCurrency(accum),
            b.asset.formatCurrency(b.asset.cost - accum),
            b.asset.depreciationMethod,
          ];
        }).toList();
        break;
      case 'Maintenance Report':
        headers = ['Asset Code', 'Date', 'Details', 'Cost'];
        for (var b in filtered) {
          for (var m in b.maintenanceRecords) {
            rows.add([m.assetCode, m.maintenanceDate, m.details, 'EGP ${_formatNumber(m.cost)}']);
          }
        }
        break;
      case 'Verification / Audit Report':
        headers = ['Timestamp', 'Action', 'Details', 'User'];
        for (var b in filtered) {
          for (var log in b.auditLogs) {
            final dateStr = DateTime.fromMillisecondsSinceEpoch(log.timestamp).toLocal().toString().split('.')[0];
            rows.add([dateStr, log.action, log.details, log.userId]);
          }
        }
        break;
      case 'Disposal Report':
        headers = ['Asset Code', 'Name', 'Cost', 'Salvage Value', 'NBV at Disposal'];
        final disposed = filtered.where((b) => b.asset.status == 'Disposed');
        for (var b in disposed) {
          final accum = DepreciationEngine.calculateAccumulatedDepreciation(
            asset: b.asset,
            changeEstimates: b.changeEstimates,
            impairments: b.impairments,
            usageLogs: b.usageLogs,
            capitalizationThreshold: threshold,
          );
          rows.add([b.asset.assetCode, b.asset.name, b.asset.formatCurrency(b.asset.cost), b.asset.formatCurrency(b.asset.salvageValue), b.asset.formatCurrency(b.asset.cost - accum)]);
        }
        break;
      case 'Impairment Report':
        headers = ['Asset Code', 'Assessment Date', 'Impairment Loss', 'Recoverable Amount', 'Is Reversal'];
        for (var b in filtered) {
          for (var imp in b.impairments) {
            rows.add([b.asset.assetCode, imp.assessmentDate, b.asset.formatCurrency(imp.impairmentLoss), b.asset.formatCurrency(imp.recoverableAmount), imp.isReversal ? 'Yes' : 'No']);
          }
        }
        break;
      case 'Change Estimate Report':
        headers = ['Asset Code', 'Date', 'Old Useful Life', 'New Useful Life', 'Old Salvage', 'New Salvage', 'Rationale'];
        for (var b in filtered) {
          for (var ce in b.changeEstimates) {
            rows.add([b.asset.assetCode, ce.changeDate, '${ce.oldUsefulLifeYears} Yrs', '${ce.newUsefulLifeYears} Yrs', b.asset.formatCurrency(ce.oldSalvageValue), b.asset.formatCurrency(ce.newSalvageValue), ce.rationale]);
          }
        }
        break;
    }

    if (rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppLocalizations.of(context)!.translate('no_historical_logs_for')} ${_localizeReportTitle(context, reportName)}.')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportPreviewScreen(
          title: reportName,
          format: type,
          headers: headers,
          rows: rows,
        ),
      ),
    );
  }

  int _countActiveAssetsAsOf(List<AssetReportBundle> bundles, DateTime date) {
    int count = 0;
    for (var b in bundles) {
      final inService = DepreciationEngine.parseDate(b.asset.inServiceDate);
      if (inService.isBefore(date) || inService.isAtSameMomentAs(date)) {
        if (b.asset.status == 'Active') {
          count++;
        }
      }
    }
    return count;
  }

  double _calculateMaintenanceCostForMonth(List<AssetReportBundle> bundles, int year, int month) {
    double total = 0.0;
    for (var b in bundles) {
      for (var rec in b.maintenanceRecords) {
        final date = DepreciationEngine.parseDate(rec.maintenanceDate);
        if (date.year == year && date.month == month) {
          total += rec.cost;
        }
      }
    }
    return total;
  }

  double _calculateTotalNbvAsOf(List<AssetReportBundle> bundles, DateTime date, double threshold) {
    double totalCost = 0.0;
    double totalAccumDep = 0.0;
    for (var b in bundles) {
      final inService = DepreciationEngine.parseDate(b.asset.inServiceDate);
      if (inService.isAfter(date)) {
        continue;
      }
      final schedule = DepreciationEngine.calculateSchedule(
        asset: b.asset,
        changeEstimates: b.changeEstimates,
        impairments: b.impairments,
        usageLogs: b.usageLogs,
        capitalizationThreshold: threshold,
        toDate: date,
      );
      double accum = 0.0;
      if (schedule.isNotEmpty) {
        final periodStr = DepreciationEngine.formatPeriod(date);
        final log = schedule.firstWhere(
          (log) => log.period == periodStr,
          orElse: () => schedule.last,
        );
        accum = log.accumulatedDepreciation;
      }
      totalCost += b.asset.cost;
      totalAccumDep += accum;
    }
    return totalCost - totalAccumDep;
  }

  String _getLocalTimeFilterLabel(BuildContext context, String filter) {
    final loc = AppLocalizations.of(context);
    if (loc == null) return filter;
    switch (filter) {
      case 'This Week':
        return loc.translate('time_filter_week');
      case 'This Month':
        return loc.translate('time_filter_month');
      case 'This Quarter':
        return loc.translate('time_filter_quarter');
      case 'This Year':
        return loc.translate('time_filter_year');
      default:
        return filter;
    }
  }

  String _localizeReportTitle(BuildContext context, String title) {
    final loc = AppLocalizations.of(context);
    if (loc == null) return title;
    switch (title) {
      case 'Fixed Asset Register':
        return loc.translate('report_fixed_asset_register');
      case 'Depreciation Schedule':
        return loc.translate('report_depreciation_schedule');
      case 'Maintenance Report':
        return loc.translate('report_maintenance_report');
      case 'Verification / Audit Report':
        return loc.translate('report_verification_audit');
      case 'Disposal Report':
        return loc.translate('report_disposal_report');
      case 'Impairment Report':
        return loc.translate('report_impairment_report');
      case 'Change Estimate Report':
        return loc.translate('report_change_estimate_report');
      default:
        return title;
    }
  }

  String _localizeReportSubtitle(BuildContext context, String title) {
    final loc = AppLocalizations.of(context);
    if (loc == null) return '';
    switch (title) {
      case 'Fixed Asset Register':
        return loc.translate('report_fixed_asset_register_desc');
      case 'Depreciation Schedule':
        return loc.translate('report_depreciation_schedule_desc');
      case 'Maintenance Report':
        return loc.translate('report_maintenance_report_desc');
      case 'Verification / Audit Report':
        return loc.translate('report_verification_audit_desc');
      case 'Disposal Report':
        return loc.translate('report_disposal_report_desc');
      case 'Impairment Report':
        return loc.translate('report_impairment_report_desc');
      case 'Change Estimate Report':
        return loc.translate('report_change_estimate_report_desc');
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF9FAFB),
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        appBar: AppBar(title: Text(AppLocalizations.of(context)!.translate('reports')), backgroundColor: Colors.white),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 64),
              const SizedBox(height: 16),
              Text(_errorMessage!, style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _loadReportData, child: Text(AppLocalizations.of(context)!.translate('retry_button'))),
            ],
          ),
        ),
      );
    }

    final filteredBundles = _getFilteredBundles();
    final filteredMaint = _getFilteredMaintenance();

    final totalAssetsCount = filteredBundles.length;
    final totalMaintenanceCount = filteredMaint.length;

    double totalNBV = 0.0;
    final Set<String> activeCategories = {};
    int thisMonthCount = 0;
    int futureScheduledCount = 0;
    int totalAuditLogsCount = 0;

    final now = DateTime.now();

    for (var b in _allBundles) {
      final a = b.asset;
      activeCategories.add(a.category);

      final accum = DepreciationEngine.calculateAccumulatedDepreciation(
        asset: a,
        changeEstimates: b.changeEstimates,
        impairments: b.impairments,
        usageLogs: b.usageLogs,
        capitalizationThreshold: threshold,
      );
      totalNBV += (a.cost - accum);

      final acq = DepreciationEngine.parseDate(a.acquiredAt);
      if (acq.year == now.year && acq.month == now.month) {
        thisMonthCount++;
      }

      for (var m in b.maintenanceRecords) {
        final mDate = DepreciationEngine.parseDate(m.maintenanceDate);
        if (mDate.isAfter(now)) {
          futureScheduledCount++;
        }
      }

      totalAuditLogsCount += b.auditLogs.length;
    }

    final categoryTags = activeCategories.toList()..sort();

    final startOfCurrentMonth = DateTime(now.year, now.month, 1);

    // Assets count growth vs previous month trend calculation:
    // ((currentMonthAssets - previousMonthAssets) / previousMonthAssets) * 100
    final prevMonthAssets = _countActiveAssetsAsOf(_allBundles, startOfCurrentMonth.subtract(const Duration(days: 1)));
    final currentMonthAssets = _countActiveAssetsAsOf(_allBundles, now);
    String? assetsBadgeText;
    bool isAssetsPositive = true;
    if (prevMonthAssets > 0) {
      final assetsPct = ((currentMonthAssets - prevMonthAssets) / prevMonthAssets) * 100;
      if (assetsPct != 0) {
        assetsBadgeText = '${assetsPct > 0 ? "+" : ""}${assetsPct.toStringAsFixed(1)}%';
        isAssetsPositive = assetsPct > 0;
      }
    }

    // Maintenance cost change vs previous month trend calculation:
    // ((currentMonthMaintCost - previousMonthMaintCost) / previousMonthMaintCost) * 100
    final prevMonthDate = DateTime(now.year, now.month - 1, 1);
    final prevMonthMaintCost = _calculateMaintenanceCostForMonth(_allBundles, prevMonthDate.year, prevMonthDate.month);
    final currentMonthMaintCost = _calculateMaintenanceCostForMonth(_allBundles, now.year, now.month);
    String? maintenanceBadgeText;
    bool isMaintenancePositive = true;
    if (prevMonthMaintCost > 0) {
      final maintPct = ((currentMonthMaintCost - prevMonthMaintCost) / prevMonthMaintCost) * 100;
      if (maintPct != 0) {
        maintenanceBadgeText = '${maintPct > 0 ? "+" : ""}${maintPct.toStringAsFixed(1)}%';
        isMaintenancePositive = maintPct > 0;
      }
    }

    // NBV change vs previous month trend calculation:
    // ((currentMonthNBV - previousMonthNBV) / previousMonthNBV) * 100
    final prevMonthNBV = _calculateTotalNbvAsOf(_allBundles, startOfCurrentMonth.subtract(const Duration(days: 1)), threshold);
    final currentMonthNBV = _calculateTotalNbvAsOf(_allBundles, now, threshold);
    String? financialBadgeText;
    bool isFinancialPositive = true;
    if (prevMonthNBV > 0) {
      final financialPct = ((currentMonthNBV - prevMonthNBV) / prevMonthNBV) * 100;
      if (financialPct != 0) {
        financialBadgeText = '${financialPct > 0 ? "+" : ""}${financialPct.toStringAsFixed(1)}%';
        isFinancialPositive = financialPct > 0;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          AppLocalizations.of(context)!.translate('reports'),
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
            onPressed: _loadReportData,
          ),
        ],
      ),
      body: SafeArea(
        child: _allBundles.isEmpty
            ? _buildEmptyState()
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildTimeTab('This Week'),
                    const SizedBox(width: 8),
                    _buildTimeTab('This Month'),
                    const SizedBox(width: 8),
                    _buildTimeTab('This Quarter'),
                    const SizedBox(width: 8),
                    _buildTimeTab('This Year'),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _buildReportCard(
                title: AppLocalizations.of(context)!.translate('assets_report_title'),
                description: AppLocalizations.of(context)!.translate('assets_report_desc'),
                icon: Icons.inventory_2_outlined,
                totalLabel: AppLocalizations.of(context)!.translate('records_found_label'),
                totalValue: '$totalAssetsCount',
                badgeText: assetsBadgeText ?? '',
                isPositiveBadge: isAssetsPositive,
                tags: categoryTags.take(3).toList(),
                onPdf: () => _exportAssetsReport('PDF', threshold),
                onExcel: () => _exportAssetsReport('Excel', threshold),
                onCsv: () => _exportAssetsReport('CSV', threshold),
              ),
              const SizedBox(height: 16),

              _buildReportCard(
                title: AppLocalizations.of(context)!.translate('maint_report_title'),
                description: AppLocalizations.of(context)!.translate('maint_report_desc'),
                icon: Icons.build_circle_outlined,
                totalLabel: AppLocalizations.of(context)!.translate('reports_generated_label'),
                totalValue: '$totalMaintenanceCount',
                badgeText: maintenanceBadgeText ?? '',
                isPositiveBadge: isMaintenancePositive,
                tags: const ['Preventive', 'Corrective', 'Emergency', 'Scheduled'],
                onPdf: () => _exportMaintenanceReport('PDF'),
                onExcel: () => _exportMaintenanceReport('Excel'),
                onCsv: () => _exportMaintenanceReport('CSV'),
              ),
              const SizedBox(height: 16),

              _buildReportCard(
                title: AppLocalizations.of(context)!.translate('financial_report_title'),
                description: AppLocalizations.of(context)!.translate('financial_report_desc'),
                icon: Icons.attach_money_rounded,
                totalLabel: AppLocalizations.of(context)!.translate('records_found_label'),
                totalValue: CurrencyFormatter.format(totalNBV),
                badgeText: financialBadgeText ?? '',
                isPositiveBadge: isFinancialPositive,
                tags: const ['Purchase', 'Maintenance', 'Depreciation', 'Disposal'],
                onPdf: () => _exportFinancialReport('PDF', threshold),
                onExcel: () => _exportFinancialReport('Excel', threshold),
                onCsv: () => _exportFinancialReport('CSV', threshold),
              ),
              const SizedBox(height: 24),

              Text(
                AppLocalizations.of(context)!.translate('recent_reports_section'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 12),

              _buildStructuredReportItem('Fixed Asset Register', 'EAS 10 standard inventory register', Icons.calendar_today_rounded, threshold),
              _buildStructuredReportItem('Depreciation Schedule', 'Prospective depreciation logging ledgers', Icons.trending_down_rounded, threshold),
              _buildStructuredReportItem('Maintenance Report', 'Historical repairs & expenses audits', Icons.build_circle_outlined, threshold),
              _buildStructuredReportItem('Verification / Audit Report', 'Verification actions logs', Icons.verified_user_outlined, threshold),
              _buildStructuredReportItem('Disposal Report', 'Retired fixed assets gains/losses ledger', Icons.delete_outline_rounded, threshold),
              _buildStructuredReportItem('Impairment Report', 'EAS 31 impairment loss allocations schedule', Icons.broken_image_outlined, threshold),
              _buildStructuredReportItem('Change Estimate Report', 'Adjustments history log', Icons.edit_note_rounded, threshold),

              const SizedBox(height: 24),

              _buildSummaryCard(
                totalReports: totalAssetsCount + totalMaintenanceCount + totalAuditLogsCount,
                thisMonth: thisMonthCount,
                scheduled: futureScheduledCount,
                automated: totalAuditLogsCount,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.analytics_outlined,
                color: AppColors.primary,
                size: 64,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              AppLocalizations.of(context)!.translate('no_assets_registered'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context)!.translate('reports_register_prompt'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop(); // Go back to dashboard to add assets
                },
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: Text(
                  AppLocalizations.of(context)!.translate('register_asset_action'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeTab(String label) {
    final isSelected = _timeFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          _timeFilter = label;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? AppColors.primary : const Color(0xFFE4E7EC)),
        ),
        child: Text(
          _getLocalTimeFilterLabel(context, label),
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildReportCard({
    required String title,
    required String description,
    required IconData icon,
    required String totalLabel,
    required String totalValue,
    required String badgeText,
    required bool isPositiveBadge,
    required List<String> tags,
    required VoidCallback onPdf,
    required VoidCallback onExcel,
    required VoidCallback onCsv,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF2F4F7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF1FE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: const Color(0xFF1E3BEA), size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 150),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        totalLabel,
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        totalValue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
                if (badgeText.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPositiveBadge ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPositiveBadge ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                          color: isPositiveBadge ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          badgeText,
                          style: TextStyle(
                            color: isPositiveBadge ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (tags.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: tags.map((t) => Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F4F7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE4E7EC)),
                  ),
                  child: Text(
                    t,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                  ),
                )).toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final buttonWidth = constraints.maxWidth < 340
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 16) / 3;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: buttonWidth,
                    child: _buildExportButton(
                      label: 'PDF',
                      color: const Color(0xFFFFEBEE),
                      textColor: const Color(0xFFC62828),
                      icon: Icons.picture_as_pdf_rounded,
                      onPressed: onPdf,
                    ),
                  ),
                  SizedBox(
                    width: buttonWidth,
                    child: _buildExportButton(
                      label: 'Excel',
                      color: const Color(0xFFE8F5E9),
                      textColor: const Color(0xFF2E7D32),
                      icon: Icons.grid_on_rounded,
                      onPressed: onExcel,
                    ),
                  ),
                  SizedBox(
                    width: buttonWidth,
                    child: _buildExportButton(
                      label: 'CSV',
                      color: const Color(0xFFE3F2FD),
                      textColor: const Color(0xFF1565C0),
                      icon: Icons.insert_drive_file_rounded,
                      onPressed: onCsv,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildExportButton({
    required String label,
    required Color color,
    required Color textColor,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: textColor, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStructuredReportItem(String title, String subtitle, IconData icon, double threshold) {
    final displayTitle = _localizeReportTitle(context, title);
    final displaySubtitle = _localizeReportSubtitle(context, title);
    return GestureDetector(
      onTap: () => _exportStructuredReport(title, threshold, 'PDF'), // Default: PDF preview
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF2F4F7)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 340;
            
            final iconWidget = Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Color(0xFFF9FAFB),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.textSecondary, size: 20),
            );
            
            final textWidget = Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayTitle,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    displaySubtitle,
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            );

            final buttons = [
              // Preview
              GestureDetector(
                onTap: () => _exportStructuredReport(title, threshold, 'PDF'),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFECEFF1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.visibility_rounded, color: AppColors.textSecondary, size: 16),
                ),
              ),
              const SizedBox(width: 8),
              // Download
              GestureDetector(
                onTap: () => _exportStructuredReport(title, threshold, 'PDF'),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE0F7FA),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.download_rounded, color: Color(0xFF00ACC1), size: 16),
                ),
              ),
              const SizedBox(width: 8),
              // Share
              GestureDetector(
                onTap: () => _exportStructuredReport(title, threshold, 'Excel'),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE8F5E9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.share_rounded, color: Color(0xFF2E7D32), size: 16),
                ),
              ),
            ];

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      iconWidget,
                      const SizedBox(width: 14),
                      textWidget,
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: buttons,
                  ),
                ],
              );
            }

            return Row(
              children: [
                iconWidget,
                const SizedBox(width: 14),
                textWidget,
                const SizedBox(width: 8),
                ...buttons,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required int totalReports,
    required int thisMonth,
    required int scheduled,
    required int automated,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2F1),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_rounded, color: Color(0xFF004D40), size: 22),
              const SizedBox(width: 10),
              Text(
                AppLocalizations.of(context)!.translate('reports_summary'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF004D40)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 420;
              if (isNarrow) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('report_summary_total'), '$totalReports')),
                        const SizedBox(width: 16),
                        Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('reports_generated_label'), '$thisMonth')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('report_summary_scheduled'), '$scheduled')),
                        const SizedBox(width: 16),
                        Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('report_summary_automated'), '$automated')),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('report_summary_total'), '$totalReports')),
                  Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('reports_generated_label'), '$thisMonth')),
                  Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('report_summary_scheduled'), '$scheduled')),
                  Expanded(child: _buildSummaryItem(AppLocalizations.of(context)!.translate('report_summary_automated'), '$automated')),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: const Color(0xFF004D40).withValues(alpha: 0.7),
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
