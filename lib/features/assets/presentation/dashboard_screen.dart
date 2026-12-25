import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_responsive.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/localization/app_localizations.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../domain/entities/asset_entities.dart';
import '../domain/entities/asset_entity.dart';
import '../domain/entities/change_estimate_entity.dart';
import '../domain/entities/impairment_entity.dart';
import '../domain/entities/usage_log_entity.dart';
import '../data/models/change_estimate_model.dart';
import '../data/models/impairment_model.dart';
import '../data/models/usage_log_model.dart';
import '../domain/utils/depreciation_engine.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_state.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    this.onNavigateToIntangible,
    this.onNavigateToMachinery,
    this.onNavigateToVehicles,
    this.onOpenDrawer,
    this.isDrawerVisible = false,
  });

  final VoidCallback? onNavigateToIntangible;
  final VoidCallback? onNavigateToMachinery;
  final VoidCallback? onNavigateToVehicles;
  final VoidCallback? onOpenDrawer;
  final bool isDrawerVisible;

  double _calculateAccumulatedDepreciation(AssetEntity asset) {
    try {
      final settingsBox = Hive.box('settings_box');
      final threshold = settingsBox.get('capitalization_threshold', defaultValue: 5000.0) as double;
      final user = FirebaseAuth.instance.currentUser;
      final orgId = user != null 
          ? (settingsBox.get('current_user_orgId_${user.uid}') as String? ?? 'org_${user.uid}') 
          : 'default_org';
      final workspaceId = user != null 
          ? (settingsBox.get('current_user_workspaceId_${user.uid}') as String? ?? 'ws_${user.uid}') 
          : 'default_workspace';

      List<ChangeEstimateEntity> changeEstimates = [];
      try {
        final changeBox = Hive.box('change_estimates_box');
        if (changeBox.isOpen) {
          changeEstimates = changeBox.values
              .map((e) => ChangeEstimateModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .where((e) => e.assetId == asset.id && e.organizationId == orgId && e.workspaceId == workspaceId)
              .toList();
        }
      } catch (_) {}

      List<ImpairmentEntity> impairments = [];
      try {
        final impBox = Hive.box('impairments_box');
        if (impBox.isOpen) {
          impairments = impBox.values
              .map((e) => ImpairmentModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .where((e) => e.assetId == asset.id && e.organizationId == orgId && e.workspaceId == workspaceId)
              .toList();
        }
      } catch (_) {}

      List<UsageLogEntity> usageLogs = [];
      try {
        final usageBox = Hive.box('usage_logs_box');
        if (usageBox.isOpen) {
          usageLogs = usageBox.values
              .map((e) => UsageLogModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .where((e) => e.assetId == asset.id && e.organizationId == orgId && e.workspaceId == workspaceId)
              .toList();
        }
      } catch (_) {}

      return DepreciationEngine.calculateAccumulatedDepreciation(
        asset: asset,
        changeEstimates: changeEstimates,
        impairments: impairments,
        usageLogs: usageLogs,
        capitalizationThreshold: threshold,
      );
    } catch (_) {}
    return asset.cost * 0.15;
  }

  String _formatCurrency(double value, String currency) {
    return CurrencyFormatter.format(value);
  }

  String _translateActivityDetails(BuildContext context, String title) {
    final loc = AppLocalizations.of(context);
    if (loc == null) return title;
    
    if (title.startsWith('Asset created: ')) {
      final assetName = title.substring('Asset created: '.length);
      return loc.translate('activity_asset_created').replaceFirst('{name}', assetName);
    }
    if (title.startsWith('Maintenance: ')) {
      final maintDetails = title.substring('Maintenance: '.length);
      return loc.translate('activity_maintenance').replaceFirst('{details}', _translateCommonPhrases(loc, maintDetails));
    }
    return _translateCommonPhrases(loc, title);
  }

  String _translateCommonPhrases(AppLocalizations loc, String text) {
    switch (text) {
      case 'Asset QR checked':
        return loc.translate('activity_qr_checked');
      case 'Asset retired':
        return loc.translate('activity_asset_retired');
      case 'Routine Maintenance':
        return loc.translate('activity_routine_maintenance');
      default:
        return text;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            isDrawerVisible ? Icons.close_rounded : Icons.menu_rounded,
            color: AppColors.primary,
            size: 26,
          ),
          onPressed: onOpenDrawer,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Builder(
              builder: (ctx) {
                final authState = ctx.watch<AuthBloc>().state;
                final photoUrl = authState is Authenticated
                    ? authState.user.photoUrl
                    : null;
                return GestureDetector(
                  onTap: () => Navigator.of(ctx).pushNamed(AppRoutes.settings),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFFECEFF1),
                    backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                        ? NetworkImage(photoUrl)
                        : null,
                    child: (photoUrl == null || photoUrl.isEmpty)
                        ? const Icon(Icons.person, color: AppColors.secondary, size: 20)
                        : null,
                  ),
                );
              },
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1.2,
            color: AppColors.primary.withValues(alpha: 0.18),
          ),
        ),
      ),
      body: BlocBuilder<AssetsBloc, AssetsState>(
        builder: (context, state) {
          List<AssetEntity> assetsList = [];
          double totalCost = 0.0;
          double totalDep = 0.0;
          double netValue = 0.0;
          int activeCount = 0;
          int maintenanceCount = 0;
          int disposedCount = 0;

          if (state is AssetsLoaded) {
            assetsList = state.assets;
            for (var asset in assetsList) {
              if (asset.status != 'Disposed' && asset.status != 'Expensed') {
                totalCost += asset.cost;
                totalDep += _calculateAccumulatedDepreciation(asset);
              }
              if (asset.status == 'Active') {
                activeCount++;
              } else if (asset.status == 'Under Maintenance') {
                maintenanceCount++;
              } else if (asset.status == 'Disposed') {
                disposedCount++;
              }
            }
            netValue = totalCost - totalDep;
          }

          // Build dynamic Latest Activities
          List<TransactionItem> activities = [];
          if (state is AssetsLoaded) {
            for (var asset in assetsList) {
              activities.add(
                TransactionItem(
                  title: _translateActivityDetails(context, 'Asset created: ${asset.name}'),
                  amount: '+${asset.formatCurrency(asset.cost)}',
                  date: asset.inServiceDate,
                  isGain: true,
                ),
              );
            }
          }

          try {
            final settingsBox = Hive.box('settings_box');
            final user = FirebaseAuth.instance.currentUser;
            final orgId = user != null 
                ? (settingsBox.get('current_user_orgId_${user.uid}') as String? ?? 'org_${user.uid}') 
                : 'default_org';
            final workspaceId = user != null 
                ? (settingsBox.get('current_user_workspaceId_${user.uid}') as String? ?? 'ws_${user.uid}') 
                : 'default_workspace';
            final maintenanceBox = Hive.box('maintenance_box');
            if (maintenanceBox.isOpen) {
              final records = maintenanceBox.values.toList();
              for (var rec in records) {
                final map = Map<String, dynamic>.from(rec as Map);
                final recordOrgId = map['organizationId'] as String? ?? 'default_org';
                final recordWorkspaceId = map['workspaceId'] as String? ?? 'default_workspace';
                if (recordOrgId != orgId || recordWorkspaceId != workspaceId) {
                  continue;
                }
                final title = map['details'] as String? ?? 'Routine Maintenance';
                final cost = (map['cost'] as num?)?.toDouble() ?? 0.0;
                final date = map['maintenanceDate'] as String? ?? '10/01/2023';
                final assetCode = map['assetCode'] as String?;
                
                // Find matching asset to format currency correctly
                final matchingAsset = assetsList.where((e) => e.assetCode == assetCode).firstOrNull;
                final formattedCost = matchingAsset != null 
                    ? matchingAsset.formatCurrency(cost) 
                    : CurrencyFormatter.format(cost);

                activities.add(
                  TransactionItem(
                    title: _translateActivityDetails(context, 'Maintenance: $title'),
                    amount: '-$formattedCost',
                    date: date,
                    isGain: false,
                  ),
                );
              }
            }
          } catch (_) {}

          try {
            final settingsBox = Hive.box('settings_box');
            final user = FirebaseAuth.instance.currentUser;
            final orgId = user != null 
                ? (settingsBox.get('current_user_orgId_${user.uid}') as String? ?? 'org_${user.uid}') 
                : 'default_org';
            final workspaceId = user != null 
                ? (settingsBox.get('current_user_workspaceId_${user.uid}') as String? ?? 'ws_${user.uid}') 
                : 'default_workspace';
            final auditLogsBox = Hive.box('audit_logs_box');
            if (auditLogsBox.isOpen) {
              final logs = auditLogsBox.values.toList();
              for (var log in logs) {
                final map = Map<String, dynamic>.from(log as Map);
                final logOrgId = map['organizationId'] as String? ?? 'default_org';
                final logWorkspaceId = map['workspaceId'] as String? ?? 'default_workspace';
                if (logOrgId != orgId || logWorkspaceId != workspaceId) {
                  continue;
                }
                final action = map['action'] as String? ?? 'VERIFICATION';
                if (action == 'QR_CHECK_IN' || action.contains('CHECK') || action.contains('VERIFY') || action.contains('SCAN')) {
                  final details = map['details'] as String? ?? 'Asset QR checked';
                  final timestamp = map['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
                  final dateStr = DateTime.fromMillisecondsSinceEpoch(timestamp)
                      .toIso8601String()
                      .split('T')
                      .first;
                  activities.add(
                    TransactionItem(
                      title: _translateActivityDetails(context, details),
                      amount: AppLocalizations.of(context)!.translate('activity_verified'),
                      date: dateStr,
                      isGain: true,
                    ),
                  );
                } else if (action == 'ASSET_DISPOSAL') {
                  final details = map['details'] as String? ?? 'Asset retired';
                  final timestamp = map['timestamp'] as int? ?? DateTime.now().millisecondsSinceEpoch;
                  final dateStr = DateTime.fromMillisecondsSinceEpoch(timestamp)
                      .toIso8601String()
                      .split('T')
                      .first;
                  activities.add(
                    TransactionItem(
                      title: _translateActivityDetails(context, details),
                      amount: AppLocalizations.of(context)!.translate('activity_disposed_label'),
                      date: dateStr,
                      isGain: false,
                    ),
                  );
                }
              }
            }
          } catch (_) {}

          activities.sort((a, b) {
            DateTime parseDate(String d) {
              try {
                final parts = d.split(RegExp(r'[-/]'));
                if (parts.length == 3) {
                  if (parts[0].length == 4) {
                    return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
                  } else {
                    return DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
                  }
                }
              } catch (_) {}
              return DateTime(1970);
            }
            return parseDate(b.date).compareTo(parseDate(a.date));
          });

          final displayActivities = activities.take(5).toList();

          final dashboardCurrency = assetsList.isNotEmpty ? assetsList.first.currency : 'EGP';
          final displayTotalCost = state is AssetsLoading ? '...' : _formatCurrency(totalCost, dashboardCurrency);
          final displayTotalDep = state is AssetsLoading ? '...' : _formatCurrency(totalDep, dashboardCurrency);
          final displayNetValue = state is AssetsLoading ? '...' : _formatCurrency(netValue, dashboardCurrency);

          final r = AppResponsive.of(context);
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: r.horizontalPadding,
              vertical: r.dp(12),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: r.maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: r.dp(16)),
                    Text(
                      AppLocalizations.of(context)!.translate('overview'),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.black,
                        fontSize: r.sp(22),
                      ),
                    ),
                    SizedBox(height: r.dp(24)),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // Responsive: small screens stack chart above legend
                        // Chart size relative to screen: max 160, min 110
                        // Chart size relative to screen: max 160, min 110
                        final chartSize = (constraints.maxWidth * 0.45).clamp(140.0, 200.0);
                        final chart = _OverviewChart(
                          totalCost: totalCost,
                          totalDepreciation: totalDep,
                          netValue: netValue,
                          diameter: chartSize,
                        );
                        final legend = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _LegendItem(
                              label: AppLocalizations.of(context)!.translate('total_assets_label'),
                              value: displayTotalCost,
                              color: AppColors.primary,
                            ),
                            SizedBox(height: r.dp(16)),
                            _LegendItem(
                              label: AppLocalizations.of(context)!.translate('depreciation'),
                              value: displayTotalDep,
                              color: const Color(0xFFFCD34D),
                            ),
                            SizedBox(height: r.dp(16)),
                            _LegendItem(
                              label: AppLocalizations.of(context)!.translate('net_book_value_nbv'),
                              value: displayNetValue,
                              color: const Color(0xFF86EFAC),
                            ),
                          ],
                        );

                        return IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: chartSize,
                                height: chartSize,
                                child: chart,
                              ),
                              SizedBox(width: r.dp(24)),
                              Expanded(child: legend),
                            ],
                          ),
                        );
                      },
                    ),
                    SizedBox(height: r.dp(28)),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: _StatusCounterCard(
                                  label: AppLocalizations.of(context)!.translate('active'),
                                  count: activeCount,
                                  color: AppColors.success,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _StatusCounterCard(
                                  label: AppLocalizations.of(context)!.translate('maintenance'),
                                  count: maintenanceCount,
                                  color: AppColors.warning,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _StatusCounterCard(
                                  label: AppLocalizations.of(context)!.translate('disposed'),
                                  count: disposedCount,
                                  color: AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    SizedBox(height: r.dp(28)),
                    _SectionHeader(
                      title: AppLocalizations.of(context)!.translate('assets_nav'),
                      actionLabel: AppLocalizations.of(context)!.translate('see_all'),
                      onActionTap: () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.categoryAssets,
                          arguments: 'All Assets',
                        );
                      },
                    ),
                    SizedBox(height: r.dp(16)),
                    _AssetTabs(
                      onNavigateToIntangible: onNavigateToIntangible,
                      onNavigateToMachinery: onNavigateToMachinery,
                      onNavigateToVehicles: onNavigateToVehicles,
                    ),
                    if (state is AssetsLoading)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (state is AssetsLoaded && assetsList.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            AppLocalizations.of(context)!.translate('no_assets_found_general'),
                            style: const TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else if (state is AssetsError)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            '${AppLocalizations.of(context)!.translate('error_occurred')}: ${state.message}',
                            style: const TextStyle(color: AppColors.danger),
                          ),
                        ),
                      )
                    else
                      ...assetsList.take(3).map((asset) => Column(
                            children: [
                              _AssetTile(asset: asset),
                              const Divider(height: 1, color: Color(0xFFECEFF1)),
                            ],
                          )),
                    SizedBox(height: r.dp(28)),
                    _SectionHeader(
                      title: AppLocalizations.of(context)!.translate('latest_activities'),
                      actionLabel: AppLocalizations.of(context)!.translate('see_all'),
                      onActionTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.of(context)!.translate('no_more_activities'),
                            ),
                          ),
                        );
                      },
                    ),
                    SizedBox(height: r.dp(16)),
                    if (displayActivities.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: r.dp(24)),
                        child: Center(
                          child: Text(
                            AppLocalizations.of(context)!.translate('no_recent_activities'),
                            style: const TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      ...displayActivities.map((activity) => Column(
                            children: [
                              _TransactionTile(transaction: activity),
                              const Divider(height: 1, color: Color(0xFFECEFF1)),
                            ],
                          )),
                    SizedBox(height: r.dp(24)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OverviewRing extends StatelessWidget {
  const _OverviewRing({
    required this.color,
    required this.value,
    required this.thickness,
    this.trackColor,
    this.startAngle = -math.pi / 2,
    this.diameter = 140,
  });

  final Color color;
  final double value;
  final double thickness;
  final Color? trackColor;
  final double startAngle;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: diameter,
      width: diameter,
      child: CustomPaint(
        painter: _RingPainter(
          color: color,
          value: value,
          strokeWidth: thickness,
          trackColor: trackColor,
          startAngle: startAngle,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.color,
    required this.value,
    required this.strokeWidth,
    required this.trackColor,
    required this.startAngle,
  });

  final Color color;
  final double value;
  final double strokeWidth;
  final Color? trackColor;
  final double startAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;

    if (trackColor != null) {
      final trackPaint = Paint()
        ..color = trackColor!
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        2 * math.pi * 0.8,
        false,
        trackPaint,
      );
    }

    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = 2 * math.pi * value;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.trackColor != trackColor;
  }

  @override
  bool shouldRebuildSemantics(covariant _RingPainter oldDelegate) => false;
}

class _OverviewChart extends StatefulWidget {
  final double totalCost;
  final double totalDepreciation;
  final double netValue;
  final double diameter;

  const _OverviewChart({
    required this.totalCost,
    required this.totalDepreciation,
    required this.netValue,
    this.diameter = 152.0,
  });

  @override
  State<_OverviewChart> createState() => _OverviewChartState();
}

class _OverviewChartState extends State<_OverviewChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  double _getSweepValue(double ratio, double maxSweep) {
    if (ratio <= 0) return 0.0;
    return maxSweep * ratio;
  }

  List<_ChartSegment> get _segments {
    final hasAssets = widget.totalCost > 0;
    final depRatio = hasAssets ? (widget.totalDepreciation / widget.totalCost) : 0.0;
    final netRatio = hasAssets ? (widget.netValue / widget.totalCost) : 0.0;

    final double maxSweep = 0.8; // Open circle leaving a 72-degree gap on the right
    const track = Color(0xFFECEFF1); // Faint background track color
    const baseStart = 15 * math.pi / 180; // Starts from bottom-right (approx 15 degrees)

    // Scale sweep based on total cost relative to EGP 5M (so it's not complete with just 1 or 2 assets)
    final double scale = hasAssets ? (widget.totalCost / 5000000.0).clamp(0.25, 1.0) : 0.25;

    if (!hasAssets) {
      return [
        _ChartSegment(
          color: AppColors.primary,
          trackColor: track,
          value: 0.0,
          startAngle: baseStart,
          thickness: 8,
        ),
        _ChartSegment(
          color: const Color(0xFFFCD34D),
          trackColor: track,
          value: 0.0,
          startAngle: baseStart,
          thickness: 8,
        ),
        _ChartSegment(
          color: const Color(0xFF86EFAC),
          trackColor: track,
          value: 0.0,
          startAngle: baseStart,
          thickness: 8,
        ),
      ];
    }

    return [
      // Outer ring: Total Assets (Blue)
      _ChartSegment(
        color: AppColors.primary,
        trackColor: track,
        value: maxSweep * scale,
        startAngle: baseStart,
        thickness: 8,
      ),
      // Middle ring: Depreciation (Yellow)
      _ChartSegment(
        color: const Color(0xFFFCD34D),
        trackColor: track,
        value: _getSweepValue(depRatio, maxSweep) * scale,
        startAngle: baseStart,
        thickness: 8,
      ),
      // Inner ring: Net Assets Value (Green)
      _ChartSegment(
        color: const Color(0xFF86EFAC),
        trackColor: track,
        value: _getSweepValue(netRatio, maxSweep) * scale,
        startAngle: baseStart,
        thickness: 8,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseDiameter = widget.diameter;
    final shrinkStep = baseDiameter * 0.19; // proportional gap between rings
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return SizedBox(
          height: baseDiameter,
          width: baseDiameter,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < _segments.length; i++)
                _OverviewRing(
                  color: _segments[i].color,
                  value: _segments[i].value * _animation.value,
                  thickness: _segments[i].thickness,
                  trackColor: _segments[i].trackColor,
                  startAngle: _segments[i].startAngle,
                  diameter: baseDiameter - i * shrinkStep,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ChartSegment {
  const _ChartSegment({
    required this.color,
    this.trackColor,
    required this.value,
    required this.startAngle,
    required this.thickness,
  });

  final Color color;
  final Color? trackColor;
  final double value;
  final double startAngle;
  final double thickness;
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF98A2B3),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF101828),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onActionTap,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.black,
              ),
            ),
            if (actionLabel != null)
              GestureDetector(
                onTap: onActionTap,
                child: Text(
                  actionLabel!,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(height: 1, color: Color(0xFFE4E7EC)),
      ],
    );
  }
}

class _AssetTabs extends StatelessWidget {
  const _AssetTabs({
    this.onNavigateToIntangible,
    this.onNavigateToMachinery,
    this.onNavigateToVehicles,
  });

  final VoidCallback? onNavigateToIntangible;
  final VoidCallback? onNavigateToMachinery;
  final VoidCallback? onNavigateToVehicles;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            physics: const BouncingScrollPhysics(),
            children: [
              _TabItem(label: AppLocalizations.of(context)!.translate('tab_recently_added'), selected: true, onTap: () {}),
              _TabItem(label: AppLocalizations.of(context)!.translate('tab_intangible'), selected: false, onTap: onNavigateToIntangible),
              _TabItem(label: AppLocalizations.of(context)!.translate('tab_machinery'), selected: false, onTap: onNavigateToMachinery),
              _TabItem(label: AppLocalizations.of(context)!.translate('tab_vehicles'), selected: false, onTap: onNavigateToVehicles),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE4E7EC)),
      ],
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.selected,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 24),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: selected
              ? const Border(
                  bottom: BorderSide(
                    color: AppColors.primary,
                    width: 2.0,
                  ),
                )
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.primary : const Color(0xFF555555),
          ),
        ),
      ),
    );
  }
}

class _AssetTile extends StatelessWidget {
  const _AssetTile({required this.asset});

  final AssetEntity asset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asset.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.of(context)!.translate('valued_at').replaceFirst('{value}', asset.formatCurrency(asset.cost)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF888888),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  AppLocalizations.of(context)!.localizeCategory(asset.category),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  asset.inServiceDate,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF888888),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final TransactionItem transaction;

  @override
  Widget build(BuildContext context) {
    Color color;
    if (transaction.amount == 'Verified' || transaction.amount == AppLocalizations.of(context)!.translate('activity_verified')) {
      color = AppColors.success;
    } else if (transaction.isGain) {
      color = AppColors.primary;
    } else {
      color = AppColors.danger;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  transaction.date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF888888),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Text(
            transaction.amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCounterCard extends StatelessWidget {
  const _StatusCounterCard({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4E7EC)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            color: color,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF667085),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count.toString(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF101828),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
