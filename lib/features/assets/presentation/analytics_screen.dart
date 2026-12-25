import 'dart:math' as math;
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
import '../domain/repositories/assets_repository.dart';
import '../domain/utils/depreciation_engine.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/localization/app_localizations.dart';

class AssetDataBundle {
  final AssetEntity asset;
  final List<ChangeEstimateEntity> changeEstimates;
  final List<ImpairmentEntity> impairments;
  final List<UsageLogEntity> usageLogs;
  final List<MaintenanceEntity> maintenanceRecords;

  AssetDataBundle({
    required this.asset,
    required this.changeEstimates,
    required this.impairments,
    required this.usageLogs,
    required this.maintenanceRecords,
  });
}

class HistoricalStat {
  final String label;
  final String periodStr;
  final double cost;
  final double depreciation;
  final double nbv;
  final int count;
  final double scheduledMaint;
  final double emergencyMaint;

  HistoricalStat({
    required this.label,
    required this.periodStr,
    required this.cost,
    required this.depreciation,
    required this.nbv,
    required this.count,
    required this.scheduledMaint,
    required this.emergencyMaint,
  });
}

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<AssetDataBundle> _bundles = [];
  List<HistoricalStat> _splineStats = [];
  List<HistoricalStat> _sixMonthStats = [];

  @override
  void initState() {
    super.initState();
    _loadAnalyticsData();
  }

  Future<void> _loadAnalyticsData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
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

            final ce = ceResult.getOrElse(() => []);
            final imp = impResult.getOrElse(() => []);
            final usage = usageResult.getOrElse(() => []);
            final maint = maintResult.getOrElse(() => []);

            return AssetDataBundle(
              asset: asset,
              changeEstimates: ce,
              impairments: imp,
              usageLogs: usage,
              maintenanceRecords: maint,
            );
          }).toList();

          final bundles = await Future.wait(futures);

          if (mounted) {
            final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

            // Generate past 6 months for spline chart
            final now = DateTime.now();
            final splineMonths = List.generate(6, (i) {
              return DateTime(now.year, now.month - (5 - i), 1);
            });
            _splineStats = _calculateHistoricalStats(bundles, splineMonths, threshold);

            // Generate past 6 months for area and bar charts
            final sixMonths = List.generate(6, (i) {
              return DateTime(now.year, now.month - (5 - i), 1);
            });
            _sixMonthStats = _calculateHistoricalStats(bundles, sixMonths, threshold);

            setState(() {
              _bundles = bundles;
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

  List<HistoricalStat> _calculateHistoricalStats(List<AssetDataBundle> bundles, List<DateTime> months, double threshold) {
    final loc = AppLocalizations.of(context);
    final List<String> monthNames = loc != null
        ? [
            loc.translate('month_jan'),
            loc.translate('month_feb'),
            loc.translate('month_mar'),
            loc.translate('month_apr'),
            loc.translate('month_may'),
            loc.translate('month_jun'),
            loc.translate('month_jul'),
            loc.translate('month_aug'),
            loc.translate('month_sep'),
            loc.translate('month_oct'),
            loc.translate('month_nov'),
            loc.translate('month_dec'),
          ]
        : ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    return months.map((m) {
      final periodStr = DepreciationEngine.formatPeriod(m);
      final monthLabel = monthNames[m.month - 1];

      double costSum = 0.0;
      double depSum = 0.0;
      int activeCount = 0;
      double scheduledCost = 0.0;
      double emergencyCost = 0.0;

      for (var b in bundles) {
        final inService = DepreciationEngine.parseDate(b.asset.inServiceDate);
        if (inService.isAfter(DateTime(m.year, m.month + 1, 1))) {
          continue; // Not in service yet at this month
        }

        final schedule = DepreciationEngine.calculateSchedule(
          asset: b.asset,
          changeEstimates: b.changeEstimates,
          impairments: b.impairments,
          usageLogs: b.usageLogs,
          capitalizationThreshold: threshold,
          toDate: m,
        );

        double accumDep = 0.0;
        if (schedule.isNotEmpty) {
          final log = schedule.firstWhere(
            (log) => log.period == periodStr,
            orElse: () => schedule.last,
          );
          accumDep = log.accumulatedDepreciation;
        }

        costSum += b.asset.cost;
        depSum += accumDep;
        if (b.asset.status == 'Active') {
          activeCount++;
        }

        for (var maint in b.maintenanceRecords) {
          final maintDate = DepreciationEngine.parseDate(maint.maintenanceDate);
          if (maintDate.year == m.year && maintDate.month == m.month) {
            final isEmergency = maint.details.toLowerCase().contains('emergency') ||
                maint.details.toLowerCase().contains('urgent') ||
                maint.details.toLowerCase().contains('breakdown') ||
                maint.details.toLowerCase().contains('fail');
            if (isEmergency) {
              emergencyCost += maint.cost;
            } else {
              scheduledCost += maint.cost;
            }
          }
        }
      }

      return HistoricalStat(
        label: monthLabel,
        periodStr: periodStr,
        cost: costSum,
        depreciation: depSum,
        nbv: costSum - depSum,
        count: activeCount,
        scheduledMaint: scheduledCost,
        emergencyMaint: emergencyCost,
      );
    }).toList();
  }

  String _localizeCategory(BuildContext context, String category) {
    return AppLocalizations.of(context)?.localizeCategory(category) ?? category;
  }

  String _localizeStatus(BuildContext context, String status) {
    return AppLocalizations.of(context)?.localizeStatus(status) ?? status;
  }



  bool _hasEnoughSplineData() {
    final activeMonths = _splineStats.where((s) => s.cost > 0 || s.depreciation > 0).length;
    return activeMonths >= 2;
  }

  bool _hasSixMonthData() {
    return _sixMonthStats.any((s) => s.count > 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF9FAFB),
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 64),
                const SizedBox(height: 16),
                Text(AppLocalizations.of(context)!.translate('failed_load_analytics'), style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(_errorMessage!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _loadAnalyticsData,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                  child: Text(AppLocalizations.of(context)!.translate('retry_button')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final threshold = Hive.box('settings_box').get('capitalization_threshold', defaultValue: 5000.0) as double;

    double totalCost = 0.0;
    double totalAccumDep = 0.0;
    int activeAssetsCount = 0;

    final Map<String, int> categoryCounts = {};
    final Map<String, double> categoryCosts = {};
    final Map<String, double> categoryNBV = {};
    final Map<String, double> categoryAccumDep = {};
    final Map<String, double> categorySalvage = {};
    final Map<String, int> statusCounts = {};

    final List<AssetDataBundle> nearEndBundles = [];
    final List<AssetDataBundle> underMaintBundles = [];
    final List<AssetDataBundle> impairedBundles = [];

    for (var b in _bundles) {
      final asset = b.asset;
      totalCost += asset.cost;

      final accum = DepreciationEngine.calculateAccumulatedDepreciation(
        asset: asset,
        changeEstimates: b.changeEstimates,
        impairments: b.impairments,
        usageLogs: b.usageLogs,
        capitalizationThreshold: threshold,
      );
      totalAccumDep += accum;

      // Normalise categories to map them nicely
      String catKey = asset.category;
      categoryCounts[catKey] = (categoryCounts[catKey] ?? 0) + 1;
      categoryCosts[catKey] = (categoryCosts[catKey] ?? 0.0) + asset.cost;
      categoryNBV[catKey] = (categoryNBV[catKey] ?? 0.0) + (asset.cost - accum);
      categoryAccumDep[catKey] = (categoryAccumDep[catKey] ?? 0.0) + accum;
      categorySalvage[catKey] = (categorySalvage[catKey] ?? 0.0) + asset.salvageValue;

      statusCounts[asset.status] = (statusCounts[asset.status] ?? 0) + 1;

      if (asset.status == 'Active') {
        activeAssetsCount++;
      }

      if (asset.status.toLowerCase().contains('maintenance') || asset.status.toLowerCase().contains('repair')) {
        underMaintBundles.add(b);
      }

      if (asset.status.toLowerCase().contains('impaired') || b.impairments.isNotEmpty) {
        impairedBundles.add(b);
      }

      final inService = DepreciationEngine.parseDate(asset.inServiceDate);
      final totalMonths = asset.usefulLifeYears * 12;
      final now = DateTime.now();
      final elapsedMonths = (now.year - inService.year) * 12 + (now.month - inService.month);
      final remainingMonths = totalMonths - elapsedMonths;
      if (remainingMonths <= 12 || (totalMonths > 0 && remainingMonths / totalMonths <= 0.2)) {
        nearEndBundles.add(b);
      }
    }

    double netBookValue = totalCost - totalAccumDep;

    int activeDepreciationSchedulesCount = 0;
    for (var b in _bundles) {
      if (b.asset.status == 'Active') {
        final schedule = DepreciationEngine.calculateSchedule(
          asset: b.asset,
          changeEstimates: b.changeEstimates,
          impairments: b.impairments,
          usageLogs: b.usageLogs,
          capitalizationThreshold: threshold,
        );
        if (schedule.isNotEmpty) {
          activeDepreciationSchedulesCount++;
        }
      }
    }

    // Total Asset Cost growth vs previous month formula:
    // ((currentMonthCost - previousMonthCost) / previousMonthCost) * 100
    String? costBadge;
    if (_splineStats.length >= 2) {
      final prevCost = _splineStats[_splineStats.length - 2].cost;
      final currCost = _splineStats.last.cost;
      if (prevCost > 0) {
        final pct = ((currCost - prevCost) / prevCost) * 100;
        if (pct != 0) {
          costBadge = '${pct > 0 ? "+" : ""}${pct.toStringAsFixed(1)}%';
        }
      }
    }

    // Asset count growth vs previous month formula:
    // ((currentMonthCount - previousMonthCount) / previousMonthCount) * 100
    String? assetGrowthBadge;
    bool isAssetGrowthPositive = true;
    if (_sixMonthStats.length >= 2) {
      final prevCount = _sixMonthStats[_sixMonthStats.length - 2].count;
      final currCount = _sixMonthStats.last.count;
      if (prevCount > 0) {
        final pct = ((currCount - prevCount) / prevCount) * 100;
        if (pct != 0) {
          assetGrowthBadge = '${pct > 0 ? "+" : ""}${pct.toStringAsFixed(1)}%';
          isAssetGrowthPositive = pct > 0;
        }
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Builder(
          builder: (context) {
            return IconButton(
              icon: const Icon(Icons.menu_rounded, color: Color(0xFF1E3BEA)),
              onPressed: () {
                Scaffold.of(context).openDrawer();
              },
            );
          },
        ),
        actions: [
          Builder(
            builder: (ctx) {
              final authState = ctx.watch<AuthBloc>().state;
              final photoUrl = authState is Authenticated
                  ? authState.user.photoUrl
                  : null;
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).pushNamed(AppRoutes.settings),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFFFD54F),
                    backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                        ? NetworkImage(photoUrl)
                        : null,
                    child: (photoUrl == null || photoUrl.isEmpty)
                        ? const Icon(Icons.person_rounded, size: 20, color: Colors.white)
                        : null,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Large Title Header
              Text(
                AppLocalizations.of(context)!.translate('analytics'),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 24),

              // Responsive text based KPI section
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 400;
                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildRefKPIItem(
                          title: AppLocalizations.of(context)!.translate('total_asset_cost'),
                          value: CurrencyFormatter.format(totalCost),
                          secondaryLabel: AppLocalizations.of(context)!.translate('active_assets_kpi').replaceFirst('{count}', activeAssetsCount.toString()),
                          badge: costBadge,
                        ),
                        const SizedBox(height: 20),
                        _buildRefKPIItem(
                          title: AppLocalizations.of(context)!.translate('accumulated_depreciation'),
                          value: CurrencyFormatter.format(totalAccumDep),
                          secondaryLabel: activeDepreciationSchedulesCount > 0
                              ? AppLocalizations.of(context)!.translate('active_depreciation_schedules_kpi').replaceFirst('{count}', activeDepreciationSchedulesCount.toString())
                              : null,
                        ),
                        const SizedBox(height: 20),
                        _buildRefKPIItem(
                          title: AppLocalizations.of(context)!.translate('net_book_value_nbv_title'),
                          value: CurrencyFormatter.format(netBookValue),
                        ),
                        const SizedBox(height: 20),
                        _buildRefKPIItem(
                          title: AppLocalizations.of(context)!.translate('capitalization_threshold'),
                          value: CurrencyFormatter.format(threshold),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildRefKPIItem(
                              title: AppLocalizations.of(context)!.translate('total_asset_cost'),
                              value: CurrencyFormatter.format(totalCost),
                              secondaryLabel: AppLocalizations.of(context)!.translate('active_assets_kpi').replaceFirst('{count}', activeAssetsCount.toString()),
                              badge: costBadge,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildRefKPIItem(
                              title: AppLocalizations.of(context)!.translate('accumulated_depreciation'),
                              value: CurrencyFormatter.format(totalAccumDep),
                              secondaryLabel: activeDepreciationSchedulesCount > 0
                                  ? AppLocalizations.of(context)!.translate('active_depreciation_schedules_kpi').replaceFirst('{count}', activeDepreciationSchedulesCount.toString())
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildRefKPIItem(
                              title: AppLocalizations.of(context)!.translate('net_book_value_nbv_title'),
                              value: CurrencyFormatter.format(netBookValue),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildRefKPIItem(
                              title: AppLocalizations.of(context)!.translate('capitalization_threshold'),
                              value: CurrencyFormatter.format(threshold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 36),

              // Asset Value Trend Chart Title & Legend
              // Asset Value Trend Chart Title & Legend
              Text(
                AppLocalizations.of(context)!.translate('asset_value_trend_title'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _LegendDot(color: const Color(0xFF673AB7), label: AppLocalizations.of(context)!.translate('total_asset_cost')),
                  _LegendDot(color: const Color(0xFF00E676), label: AppLocalizations.of(context)!.translate('net_book_value')),
                  _LegendDot(color: const Color(0xFFFFB300), label: AppLocalizations.of(context)!.translate('accumulated_depreciation')),
                  _LegendDot(color: const Color(0xFF1B5E20), label: AppLocalizations.of(context)!.translate('maintenance')),
                ],
              ),
              const SizedBox(height: 16),

              // Spline Chart Card (Valuation & Depreciation Trend)
              _hasEnoughSplineData()
                  ? SizedBox(
                      height: 240,
                      child: CustomPaint(
                        size: const Size(double.infinity, 240),
                        painter: _SplineChartPainter(
                          stats: _splineStats,
                          localizations: AppLocalizations.of(context)!,
                        ),
                      ),
                    )
                  : _buildEmptyState(
                      AppLocalizations.of(context)!.translate('not_enough_history_data'),
                      Icons.trending_down_rounded,
                    ),
              const SizedBox(height: 36),

              // Analysis Section
              // Analysis Section
              Text(
                AppLocalizations.of(context)!.translate('analysis_section_title'),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 1.5,
                color: const Color(0xFFE4E7EC),
              ),
              const SizedBox(height: 16),

              // Legend
              if (totalCost > 0) ...[
                Row(
                  children: [
                    _LegendDot(color: const Color(0xFF1E3BEA), label: AppLocalizations.of(context)!.translate('value_on_registration_legend')),
                    const SizedBox(width: 16),
                    _LegendDot(color: const Color(0xFF00E676), label: AppLocalizations.of(context)!.translate('current_value_legend')),
                    const SizedBox(width: 16),
                    _LegendDot(color: const Color(0xFF1B5E20), label: AppLocalizations.of(context)!.translate('projected_increase_legend')),
                  ],
                ),
                const SizedBox(height: 24),
              ],

              ...() {
                final categoriesToRender = [
                  'Intangible',
                  'Machinery',
                  'Vehicles',
                  'C. Hardware',
                  'C. Software',
                  'Furniture',
                  'Fixed',
                  'Contracts'
                ].where((cat) {
                  final cost = categoryCosts[cat] ?? 0.0;
                  final count = categoryCounts[cat] ?? 0;
                  final dep = categoryAccumDep[cat] ?? 0.0;
                  return cost > 0.0 || count > 0 || dep > 0.0;
                }).toList();

                if (categoriesToRender.isEmpty) {
                  return [
                    _buildEmptyState(
                      AppLocalizations.of(context)!.translate('no_asset_data_available'),
                      Icons.inventory_2_outlined,
                    )
                  ];
                }

                return categoriesToRender.map((cat) {
                  return _buildCategoryAnalysisRow(
                    _localizeCategory(context, cat),
                    categoryCosts[cat] ?? 0,
                    categoryNBV[cat] ?? 0,
                    categoryAccumDep[cat] ?? 0,
                    categorySalvage[cat] ?? 0,
                  );
                }).toList();
              }(),

              const SizedBox(height: 36),

              // Asset Trends Card (Dashboard Section removed, flats directly)
              _PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context)!.translate('asset_trends_title'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppLocalizations.of(context)!.translate('six_months_overview_subtitle'),
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        if (assetGrowthBadge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isAssetGrowthPositive ? const Color(0xFFE0F2F1) : const Color(0xFFFFEBEE),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAssetGrowthPositive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                                  color: isAssetGrowthPositive ? const Color(0xFF004D40) : const Color(0xFFC62828),
                                  size: 12,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  assetGrowthBadge,
                                  style: TextStyle(
                                      color: isAssetGrowthPositive ? const Color(0xFF004D40) : const Color(0xFFC62828),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _hasSixMonthData()
                        ? SizedBox(
                            height: 180,
                            child: CustomPaint(
                              size: const Size(double.infinity, 180),
                              painter: _AreaSplineChartPainter(
                                stats: _sixMonthStats,
                                localizations: AppLocalizations.of(context)!,
                              ),
                            ),
                          )
                        : Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Column(
                                children: [
                                  const Icon(Icons.show_chart_rounded, size: 40, color: AppColors.textMuted),
                                  const SizedBox(height: 8),
                                  Text(
                                    AppLocalizations.of(context)!.translate('no_asset_data_available'),
                                    style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Donut charts side-by-side or stacked
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 600;
                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildDonutCard(
                            AppLocalizations.of(context)!.translate('by_category_donut'),
                            categoryCounts,
                            const [
                              Color(0xFF00B0FF),
                              Color(0xFFFF8A00),
                              Color(0xFF9C27B0),
                              Color(0xFF1BA462),
                              Color(0xFF1E3BEA)
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildDonutCard(
                            AppLocalizations.of(context)!.translate('by_status_donut'),
                            statusCounts,
                            const [
                              Color(0xFF1BA462),
                              Color(0xFFFF8A00),
                              Color(0xFFFF4D4F),
                              Color(0xFF98A2B3),
                              Color(0xFF1E3BEA)
                            ],
                          ),
                        ),
                      ],
                    );
                  } else {
                    return Column(
                      children: [
                        _buildDonutCard(
                          AppLocalizations.of(context)!.translate('by_category_donut'),
                          categoryCounts,
                          const [
                            Color(0xFF00B0FF),
                            Color(0xFFFF8A00),
                            Color(0xFF9C27B0),
                            Color(0xFF1BA462),
                            Color(0xFF1E3BEA)
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildDonutCard(
                          AppLocalizations.of(context)!.translate('by_status_donut'),
                          statusCounts,
                          const [
                            Color(0xFF1BA462),
                            Color(0xFFFF8A00),
                            Color(0xFFFF4D4F),
                            Color(0xFF98A2B3),
                            Color(0xFF1E3BEA)
                          ],
                        ),
                      ],
                    );
                  }
                },
              ),
              const SizedBox(height: 20),

              // Maintenance Costs bar chart card
              _buildMaintenanceCostsChartCard(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF2F4F7)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRefKPIItem({
    required String title,
    required String value,
    String? secondaryLabel,
    String? badge,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.6,
          ),
        ),
        if (secondaryLabel != null || badge != null) ...[
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (secondaryLabel != null)
                Expanded(
                  child: Text(
                    secondaryLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              if (secondaryLabel != null && badge != null) const SizedBox(width: 8),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Color(0xFF2E7D32),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCategoryAnalysisRow(String label, double cost, double nbv, double accumDep, double salvage) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _CategoryProgressBar(
              cost: cost,
              nbv: nbv,
              accumDep: accumDep,
              salvage: salvage,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDonutCard(String title, Map<String, dynamic> counts, List<Color> colors) {
    final values = counts.values.map((e) => (e as num).toDouble()).toList();
    final total = values.fold(0.0, (s, v) => s + v);

    return _PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 20),
          if (counts.isNotEmpty)
            Column(
              children: [
                Center(
                  child: SizedBox(
                    width: 110,
                    height: 110,
                    child: CustomPaint(
                      size: const Size(110, 110),
                      painter: _DonutChartPainter(
                        percentages: _calculatePercentages(values),
                        colors: colors,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(counts.length, (idx) {
                    final key = counts.keys.toList()[idx];
                    final count = counts[key]!;
                    final percentage = total > 0 ? (count / total * 100).toStringAsFixed(0) : '0';
                    final isCategory = title == AppLocalizations.of(context)!.translate('by_category_donut');
                    final displayKey = isCategory
                        ? _localizeCategory(context, key)
                        : _localizeStatus(context, key);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: colors[idx % colors.length],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$displayKey ($percentage%)',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '$count',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ],
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(AppLocalizations.of(context)!.translate('no_asset_data_available'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMaintenanceCostsChartCard() {
    final hasMaintData = _sixMonthStats.any((s) => s.scheduledMaint > 0 || s.emergencyMaint > 0);
    return _PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)!.translate('maintenance_costs_chart_title'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            AppLocalizations.of(context)!.translate('maint_costs_chart_subtitle'),
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          if (hasMaintData)
            Column(
              children: [
                SizedBox(
                  height: 160,
                  child: CustomPaint(
                    size: const Size(double.infinity, 160),
                    painter: _BarChartPainter(stats: _sixMonthStats),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _LegendDotSquare(color: AppColors.danger, label: AppLocalizations.of(context)!.translate('maint_emergency_legend')),
                    const SizedBox(width: 20),
                    _LegendDotSquare(color: const Color(0xFF00ACC1), label: AppLocalizations.of(context)!.translate('maint_scheduled_legend')),
                  ],
                ),
              ],
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(AppLocalizations.of(context)!.translate('no_maintenance_records_available'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

  List<double> _calculatePercentages(List<double> values) {
    final total = values.fold(0.0, (sum, val) => sum + val);
    if (total == 0) return [];
    return values.map((val) => val / total).toList();
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _LegendDotSquare extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDotSquare({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _CategoryProgressBar extends StatelessWidget {
  final double cost;
  final double nbv;
  final double accumDep;
  final double salvage;

  const _CategoryProgressBar({
    required this.cost,
    required this.nbv,
    required this.accumDep,
    required this.salvage,
  });

  @override
  Widget build(BuildContext context) {
    final total = cost > 0 ? cost : 1.0;
    final w1 = cost > 0 ? (nbv / total) : 0.0;
    final w2 = cost > 0 ? (accumDep / total) : 0.0;
    final w3 = cost > 0 ? (salvage / total) : 0.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 6,
        child: Row(
          children: [
            if (w1 > 0)
              Expanded(
                flex: (w1 * 100).round().clamp(1, 100),
                child: Container(color: const Color(0xFF1E3BEA)), // Blue/Purple
              ),
            if (w1 > 0 && (w2 > 0 || w3 > 0)) const SizedBox(width: 2),
            if (w2 > 0)
              Expanded(
                flex: (w2 * 100).round().clamp(1, 100),
                child: Container(color: const Color(0xFF00E676)), // Light Green
              ),
            if (w2 > 0 && w3 > 0) const SizedBox(width: 2),
            if (w3 > 0)
              Expanded(
                flex: (w3 * 100).round().clamp(1, 100),
                child: Container(color: const Color(0xFF1B5E20)), // Dark Green
              ),
            if (cost == 0)
              Expanded(
                child: Container(color: const Color(0xFFE4E7EC)),
              ),
          ],
        ),
      ),
    );
  }
}

class _PremiumCard extends StatelessWidget {
  final Widget child;

  const _PremiumCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
      child: child,
    );
  }
}

class _SplineChartPainter extends CustomPainter {
  final List<HistoricalStat> stats;
  final AppLocalizations localizations;

  _SplineChartPainter({required this.stats, required this.localizations});

  @override
  void paint(Canvas canvas, Size size) {
    if (stats.isEmpty) return;

    final paintLine1 = Paint()
      ..color = const Color(0xFF673AB7) // Purple
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final paintLine2 = Paint()
      ..color = const Color(0xFF00E676) // Light Green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final paintLine3 = Paint()
      ..color = const Color(0xFFFFB300) // Yellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final paintLine4 = Paint()
      ..color = const Color(0xFF1B5E20) // Dark Green / Forest Green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    final double paddingLeft = 35.0;
    final double paddingBottom = 25.0;
    final double chartWidth = size.width - paddingLeft;
    final double chartHeight = size.height - paddingBottom;

    final gridPaint = Paint()
      ..color = const Color(0xFFE4E7EC)
      ..strokeWidth = 1.0;

    double maxVal = 1000.0;
    for (var s in stats) {
      final totalMaint = s.scheduledMaint + s.emergencyMaint;
      maxVal = math.max(maxVal, math.max(s.cost, math.max(s.depreciation, math.max(s.nbv, totalMaint))));
    }

    double divisor = 1.0;
    if (maxVal >= 1000000) {
      divisor = 1000000.0;
    } else if (maxVal >= 1000) {
      divisor = 1000.0;
    }

    double scaledMax = maxVal / divisor;
    double roundedMax = ((scaledMax / 4).ceil() * 4).toDouble();
    if (roundedMax == 0) roundedMax = 8.0;
    final double finalMax = roundedMax * divisor;

    final double stepY = chartHeight / 4;
    final List<double> valuesY = [
      roundedMax,
      roundedMax * 0.75,
      roundedMax * 0.5,
      roundedMax * 0.25,
      0.0,
    ];

    // Horizontal grid lines and Y labels
    for (int i = 0; i <= 4; i++) {
      final y = stepY * i;
      canvas.drawLine(Offset(paddingLeft, y), Offset(size.width, y), gridPaint);

      textPainter.text = TextSpan(
        text: valuesY[i].toStringAsFixed(1),
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 10, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(2, y - textPainter.height / 2));
    }

    // X Axis Months
    final double stepX = stats.length > 1 ? chartWidth / (stats.length - 1) : chartWidth;
    for (int i = 0; i < stats.length; i++) {
      final x = stats.length > 1 ? paddingLeft + stepX * i : paddingLeft + chartWidth / 2;
      textPainter.text = TextSpan(
        text: stats[i].label,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 10, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, size.height - 18));
    }

    // Draw Y axis title
    textPainter.text = TextSpan(
      text: localizations.translate('value_currency_label').replaceFirst('{currency}', CurrencyFormatter.activeCurrency),
      style: const TextStyle(color: AppColors.textSecondary, fontSize: 8, fontWeight: FontWeight.bold),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(paddingLeft + 5, 2));

    // Draw X axis title
    textPainter.text = TextSpan(
      text: localizations.translate('month_label'),
      style: const TextStyle(color: AppColors.textSecondary, fontSize: 8, fontWeight: FontWeight.bold),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(size.width - textPainter.width - 5, chartHeight + 5));

    double scale(double value) {
      if (finalMax == 0) return chartHeight;
      final normalized = value / finalMax;
      return chartHeight - (normalized * chartHeight);
    }

    final List<Offset> points = [];
    for (int i = 0; i < stats.length; i++) {
      points.add(Offset(paddingLeft + stepX * i, scale(stats[i].cost)));
    }

    _drawSpline(canvas, stats.map((e) => e.cost).toList(), stepX, paddingLeft, scale, paintLine1);
    _drawSpline(canvas, stats.map((e) => e.nbv).toList(), stepX, paddingLeft, scale, paintLine2);
    _drawSpline(canvas, stats.map((e) => e.depreciation).toList(), stepX, paddingLeft, scale, paintLine3);
    _drawSpline(canvas, stats.map((e) => e.scheduledMaint + e.emergencyMaint).toList(), stepX, paddingLeft, scale, paintLine4);

    // Draw interactive marker / Tooltip at the last month (latest data point)
    if (stats.isNotEmpty && points.isNotEmpty) {
      final targetIdx = stats.length - 1;
      final x = paddingLeft + stepX * targetIdx;
      
      final yCost = scale(stats[targetIdx].cost);
      final yNbv = scale(stats[targetIdx].nbv);
      final yDep = scale(stats[targetIdx].depreciation);
      
      // Draw vertical dotted line
      final dottedPaint = Paint()
        ..color = const Color(0xFF98A2B3)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      double currentY = math.min(yCost, math.min(yNbv, yDep));
      while (currentY < chartHeight) {
        canvas.drawLine(Offset(x, currentY), Offset(x, math.min(currentY + 4, chartHeight)), dottedPaint);
        currentY += 8;
      }
      
      // Draw dots on lines
      void drawDot(double y, Color color) {
        final dotPaint = Paint()..color = color;
        final whitePaint = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(x, y), 5, dotPaint);
        canvas.drawCircle(Offset(x, y), 3, whitePaint);
      }
      
      drawDot(yCost, const Color(0xFF673AB7));
      drawDot(yNbv, const Color(0xFF00E676));
      drawDot(yDep, const Color(0xFFFFB300));
      
      // Draw Tooltip Box (aligned left of the last point to fit screen)
      final tooltipWidth = 140.0;
      final tooltipHeight = 62.0;
      final tooltipRect = Rect.fromLTWH(x - tooltipWidth - 10, chartHeight / 2 - tooltipHeight / 2, tooltipWidth, tooltipHeight);
      final tooltipRRect = RRect.fromRectAndRadius(tooltipRect, const Radius.circular(8));
      
      final tooltipBgPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final tooltipBorderPaint = Paint()
        ..color = const Color(0xFFE4E7EC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
        
      canvas.drawRRect(tooltipRRect, tooltipBgPaint);
      canvas.drawRRect(tooltipRRect, tooltipBorderPaint);
      
      // Print text inside the tooltip
      final stat = stats[targetIdx];
      final currency = CurrencyFormatter.activeCurrency;
      
      String formatVal(double v) {
        if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
        if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
        return v.toStringAsFixed(0);
      }
      
      final tooltipFormat = localizations.translate('spline_tooltip_format');
      final tooltipText = tooltipFormat
          .replaceFirst('{month}', stat.label)
          .replaceFirst('{currency}', currency)
          .replaceFirst('{cost}', formatVal(stat.cost))
          .replaceFirst('{nbv}', formatVal(stat.nbv))
          .replaceFirst('{dep}', formatVal(stat.depreciation));

      textPainter.text = TextSpan(
        text: tooltipText,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          height: 1.3,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - tooltipWidth - 5, chartHeight / 2 - tooltipHeight / 2 + 5));
    }
  }

  void _drawSpline(Canvas canvas, List<double> values, double stepX, double paddingLeft, double Function(double) scale, Paint paint) {
    if (values.length < 2) {
      if (values.length == 1) {
        final y = scale(values[0]);
        canvas.drawCircle(Offset(paddingLeft + stepX / 2, y), 5, paint..style = PaintingStyle.fill);
      }
      return;
    }

    final path = Path();
    final List<Offset> points = [];
    for (int i = 0; i < values.length; i++) {
      points.add(Offset(paddingLeft + stepX * i, scale(values[i])));
    }

    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlPoint1 = Offset(p0.dx + (p1.dx - p0.dx) / 2, p0.dy);
      final controlPoint2 = Offset(p0.dx + (p1.dx - p0.dx) / 2, p1.dy);
      path.cubicTo(controlPoint1.dx, controlPoint1.dy, controlPoint2.dx, controlPoint2.dy, p1.dx, p1.dy);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SplineChartPainter oldDelegate) => oldDelegate.stats != stats;
}

class _AreaSplineChartPainter extends CustomPainter {
  final List<HistoricalStat> stats;
  final AppLocalizations localizations;

  _AreaSplineChartPainter({required this.stats, required this.localizations});

  @override
  void paint(Canvas canvas, Size size) {
    if (stats.isEmpty) return;

    final double paddingLeft = 30.0;
    final double paddingBottom = 20.0;
    final double chartWidth = size.width - paddingLeft;
    final double chartHeight = size.height - paddingBottom;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    final gridPaint = Paint()
      ..color = const Color(0xFFF2F4F7)
      ..strokeWidth = 1.0;

    double maxVal = 10.0;
    for (var s in stats) {
      if (s.count > maxVal) maxVal = s.count.toDouble();
    }
    // Round to clean multiples of 20
    double roundedMax = ((maxVal / 20).ceil() * 20).toDouble();
    if (roundedMax == 0) roundedMax = 80.0;

    final double stepY = chartHeight / 4;
    final List<double> valuesY = [
      roundedMax,
      roundedMax * 0.75,
      roundedMax * 0.5,
      roundedMax * 0.25,
      0.0,
    ];

    for (int i = 0; i <= 4; i++) {
      final y = stepY * i;
      canvas.drawLine(Offset(paddingLeft, y), Offset(size.width, y), gridPaint);

      textPainter.text = TextSpan(
        text: valuesY[i].toStringAsFixed(0),
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 9, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(2, y - textPainter.height / 2));
    }

    final double stepX = stats.length > 1 ? chartWidth / (stats.length - 1) : chartWidth;
    for (int i = 0; i < stats.length; i++) {
      final x = stats.length > 1 ? paddingLeft + stepX * i : paddingLeft + chartWidth / 2;
      textPainter.text = TextSpan(
        text: stats[i].label,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 9, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, size.height - 14));
    }

    double scale(double value) {
      if (roundedMax == 0) return chartHeight;
      return chartHeight - ((value / roundedMax) * chartHeight);
    }

    final List<Offset> points = [];
    for (int i = 0; i < stats.length; i++) {
      points.add(Offset(stats.length > 1 ? paddingLeft + stepX * i : paddingLeft + chartWidth / 2, scale(stats[i].count.toDouble())));
    }

    if (points.length < 2) {
      if (points.length == 1) {
        final pt = points[0];
        canvas.drawCircle(pt, 5, Paint()..color = const Color(0xFF00ACC1)..style = PaintingStyle.fill);
      }
      return;
    }

    final path = Path();
    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlPoint1 = Offset(p0.dx + (p1.dx - p0.dx) / 2, p0.dy);
      final controlPoint2 = Offset(p0.dx + (p1.dx - p0.dx) / 2, p1.dy);
      path.cubicTo(controlPoint1.dx, controlPoint1.dy, controlPoint2.dx, controlPoint2.dy, p1.dx, p1.dy);
    }

    // Area Path
    final areaPath = Path.from(path);
    areaPath.lineTo(points.last.dx, chartHeight);
    areaPath.lineTo(points.first.dx, chartHeight);
    areaPath.close();

    final areaPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x3F00ACC1), Color(0x0000ACC1)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTRB(paddingLeft, 0, size.width, chartHeight))
      ..style = PaintingStyle.fill;

    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = const Color(0xFF00ACC1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, linePaint);

    // Interactive marker / Tooltip at index 3 (April, matching Reference 1)
    if (points.length > 3) {
      final targetIdx = 3;
      final targetPt = points[targetIdx];
      final targetStat = stats[targetIdx];

      // Vertical dotted line
      final dottedPaint = Paint()
        ..color = const Color(0xFF98A2B3)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;
      double currentY = targetPt.dy;
      while (currentY < chartHeight) {
        canvas.drawLine(Offset(targetPt.dx, currentY), Offset(targetPt.dx, math.min(currentY + 4, chartHeight)), dottedPaint);
        currentY += 8;
      }

      // Draw dot
      final dotPaint = Paint()..color = const Color(0xFF00ACC1);
      final whitePaint = Paint()..color = Colors.white;
      canvas.drawCircle(targetPt, 5, dotPaint);
      canvas.drawCircle(targetPt, 3, whitePaint);

      // Tooltip Box
      final tooltipRect = Rect.fromLTWH(targetPt.dx - 45, targetPt.dy - 55, 90, 42);
      final tooltipRRect = RRect.fromRectAndRadius(tooltipRect, const Radius.circular(8));
      final tooltipBgPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final tooltipBorderPaint = Paint()
        ..color = const Color(0xFFE4E7EC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      canvas.drawRRect(tooltipRRect, tooltipBgPaint);
      canvas.drawRRect(tooltipRRect, tooltipBorderPaint);

      // Text inside Tooltip
      textPainter.text = TextSpan(
        text: localizations.translate('area_tooltip_format')
            .replaceFirst('{month}', targetStat.label)
            .replaceFirst('{count}', targetStat.count.toString()),
        style: const TextStyle(color: AppColors.textPrimary, fontSize: 10, fontWeight: FontWeight.bold, height: 1.3),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(targetPt.dx - textPainter.width / 2, targetPt.dy - 50));
    }
  }

  @override
  bool shouldRepaint(covariant _AreaSplineChartPainter oldDelegate) => oldDelegate.stats != stats;
}

class _BarChartPainter extends CustomPainter {
  final List<HistoricalStat> stats;

  _BarChartPainter({required this.stats});

  String _formatCompact(double val) {
    if (val >= 1000000) {
      return '${(val / 1000000).toStringAsFixed(1)}M';
    } else if (val >= 1000) {
      return '${(val / 1000).toStringAsFixed(1)}k';
    } else {
      return val.toStringAsFixed(0);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (stats.isEmpty) return;

    final double paddingLeft = 40.0;
    final double paddingBottom = 20.0;
    final double chartWidth = size.width - paddingLeft;
    final double chartHeight = size.height - paddingBottom;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    final gridPaint = Paint()
      ..color = const Color(0xFFF2F4F7)
      ..strokeWidth = 1.0;

    double maxVal = 1000.0;
    for (var s in stats) {
      final totalVal = s.scheduledMaint + s.emergencyMaint;
      if (totalVal > maxVal) {
        maxVal = totalVal;
      }
    }
    // Round to clean multiples of 5000 matching Reference 1
    double roundedMax = ((maxVal / 5000).ceil() * 5000).toDouble();
    if (roundedMax == 0) roundedMax = 20000.0;

    final double stepY = chartHeight / 4;
    final List<String> yLabels = [
      _formatCompact(roundedMax),
      _formatCompact(roundedMax * 0.75),
      _formatCompact(roundedMax * 0.5),
      _formatCompact(roundedMax * 0.25),
      '0',
    ];

    for (int i = 0; i <= 4; i++) {
      final y = stepY * i;
      canvas.drawLine(Offset(paddingLeft, y), Offset(size.width, y), gridPaint);

      textPainter.text = TextSpan(
        text: yLabels[i],
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 9, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(2, y - textPainter.height / 2));
    }

    final double stepX = chartWidth / stats.length;
    for (int i = 0; i < stats.length; i++) {
      final x = paddingLeft + stepX * i + stepX / 2;
      textPainter.text = TextSpan(
        text: stats[i].label,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 9, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, size.height - 14));
    }

    final double barWidth = stepX * 0.45;
    final emergencyPaint = Paint()..color = AppColors.danger;
    final scheduledPaint = Paint()..color = const Color(0xFF00ACC1);

    for (int i = 0; i < stats.length; i++) {
      final s = stats[i];
      final x = paddingLeft + stepX * i + (stepX - barWidth) / 2;

      final double schedHeight = (s.scheduledMaint / roundedMax) * chartHeight;
      final double emergHeight = (s.emergencyMaint / roundedMax) * chartHeight;

      if (schedHeight > 0) {
        final schedRect = Rect.fromLTWH(
          x,
          chartHeight - schedHeight,
          barWidth,
          schedHeight,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(schedRect, const Radius.circular(3)),
          scheduledPaint,
        );
      }

      if (emergHeight > 0) {
        final emergRect = Rect.fromLTWH(
          x,
          chartHeight - schedHeight - emergHeight,
          barWidth,
          emergHeight,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(emergRect, const Radius.circular(3)),
          emergencyPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) => oldDelegate.stats != stats;
}

class _DonutChartPainter extends CustomPainter {
  final List<double> percentages;
  final List<Color> colors;

  _DonutChartPainter({required this.percentages, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    if (percentages.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final strokeWidth = radius * 0.28;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    double startAngle = -math.pi / 2;

    for (int i = 0; i < percentages.length; i++) {
      final sweepAngle = percentages[i] * 2 * math.pi;
      if (sweepAngle <= 0) continue;

      paint.color = colors[i % colors.length];

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        startAngle + 0.04,
        sweepAngle - 0.08,
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.percentages != percentages || oldDelegate.colors != colors;
}
