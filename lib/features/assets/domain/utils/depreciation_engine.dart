import 'dart:math' as math;
import '../entities/asset_entity.dart';
import '../entities/change_estimate_entity.dart';
import '../entities/impairment_entity.dart';
import '../entities/usage_log_entity.dart';

class DepreciationPeriodLog {
  final String period; // "yyyy-MM"
  final double monthlyDepreciation;
  final double accumulatedDepreciation;
  final double netBookValue;

  const DepreciationPeriodLog({
    required this.period,
    required this.monthlyDepreciation,
    required this.accumulatedDepreciation,
    required this.netBookValue,
  });

  @override
  String toString() {
    return 'PeriodLog($period, Dep: $monthlyDepreciation, Accum: $accumulatedDepreciation, NBV: $netBookValue)';
  }
}

class DepreciationEngine {
  const DepreciationEngine._();

  /// Safely parses dates of format "dd/MM/yyyy" or "yyyy-MM-dd"
  static DateTime parseDate(String dateStr) {
    try {
      final parts = dateStr.split(RegExp(r'[-/]'));
      if (parts.length == 3) {
        if (parts[0].length == 4) {
          return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
        } else {
          return DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
        }
      }
    } catch (_) {}
    return DateTime.now();
  }

  /// Formats a DateTime into "yyyy-MM"
  static String formatPeriod(DateTime date) {
    final monthStr = date.month.toString().padLeft(2, '0');
    return '${date.year}-$monthStr';
  }

  /// Evaluates if an asset's cost meets the configured capitalization threshold.
  static bool isCapitalized(double cost, double capitalizationThreshold) {
    return cost >= capitalizationThreshold;
  }

  /// Calculates dynamic depreciation schedules step-by-step from the In-Service Date.
  /// Driving UOP from real usage logs and implementing prospective adjustments and impairment reversals.
  static List<DepreciationPeriodLog> calculateSchedule({
    required AssetEntity asset,
    required List<ChangeEstimateEntity> changeEstimates,
    required List<ImpairmentEntity> impairments,
    required List<UsageLogEntity> usageLogs,
    double capitalizationThreshold = 5000.0,
    DateTime? toDate,
  }) {
    final toDateTime = toDate ?? DateTime.now();

    // 1. Capitalization Threshold Validation (EAS 10)
    if (!isCapitalized(asset.cost, capitalizationThreshold) || asset.status == 'Expensed') {
      // Expensed immediately in the in-service month:
      final inServiceDate = parseDate(asset.inServiceDate);
      final periodStr = formatPeriod(inServiceDate);
      return [
        DepreciationPeriodLog(
          period: periodStr,
          monthlyDepreciation: asset.cost,
          accumulatedDepreciation: asset.cost,
          netBookValue: 0.0,
        )
      ];
    }

    // 2. Land assets do not depreciate. Carrying value remains equal to cost (or cost minus impairment)
    final isLand = asset.category.toLowerCase() == 'land';

    // Parse commencement month
    final inServiceDate = parseDate(asset.inServiceDate);
    var currentMonth = DateTime(inServiceDate.year, inServiceDate.month, 1);
    final endMonth = DateTime(toDateTime.year, toDateTime.month, 1);

    // Initial variables for chronological loop
    double carryingValue = asset.cost;
    double accumulatedDepreciation = 0.0;
    double currentSalvage = asset.salvageValue;
    int remainingUsefulLifeMonths = asset.usefulLifeYears * 12;

    // Track But-For values (the hypothetical schedule with no impairments)
    double butForCarryingValue = asset.cost;
    int butForRemainingMonths = asset.usefulLifeYears * 12;
    double butForSalvage = asset.salvageValue;

    final List<DepreciationPeriodLog> schedule = [];

    // Map change estimates by month of occurrence
    final Map<String, ChangeEstimateEntity> monthlyChanges = {};
    for (var change in changeEstimates) {
      final changeDate = parseDate(change.changeDate);
      final key = formatPeriod(changeDate);
      monthlyChanges[key] = change;
    }

    // Map impairments by month of occurrence
    final Map<String, List<ImpairmentEntity>> monthlyImpairments = {};
    for (var imp in impairments) {
      final impDate = parseDate(imp.assessmentDate);
      final key = formatPeriod(impDate);
      monthlyImpairments.putIfAbsent(key, () => []).add(imp);
    }

    // Determine target operational usage type based on category if asset uses UOP
    final requiredUsageType = asset.usageType ?? _getRequiredUsageType(asset.category);

    // Chronological monthly simulation loop
    while (!currentMonth.isAfter(endMonth)) {
      final periodStr = formatPeriod(currentMonth);

      // Check if asset is fully depreciated (or is disposed)
      final isDisposed = asset.status == 'Disposed' && currentMonth.isAfter(inServiceDate);

      // --- Apply Change in Estimate (EAS 5 / IAS 8) ---
      if (monthlyChanges.containsKey(periodStr)) {
        final change = monthlyChanges[periodStr]!;
        // Prospective adjustment:
        currentSalvage = change.newSalvageValue;
        remainingUsefulLifeMonths = change.newUsefulLifeYears * 12;
        
        // Also apply to But-For baseline prospectively
        butForSalvage = change.newSalvageValue;
        butForRemainingMonths = change.newUsefulLifeYears * 12;
      }

      // --- Calculate Depreciation for the Month ---
      double monthlyDep = 0.0;
      double butForMonthlyDep = 0.0;

      if (!isLand && !isDisposed) {
        final method = asset.depreciationMethod.toLowerCase();
        
        if (method.contains('straight-line') || method.contains('straight line') || method.contains('sl')) {
          // Straight-Line Calculations
          if (remainingUsefulLifeMonths > 0) {
            monthlyDep = (carryingValue - currentSalvage) / remainingUsefulLifeMonths;
          }
          if (butForRemainingMonths > 0) {
            butForMonthlyDep = (butForCarryingValue - butForSalvage) / butForRemainingMonths;
          }
        } else if (method.contains('declining') || method.contains('ddb')) {
          // Double Declining Balance Calculations (200% declining balance)
          final annualRate = 2.0 / (asset.usefulLifeYears > 0 ? asset.usefulLifeYears : 1.0);
          final monthlyRate = annualRate / 12;
          
          monthlyDep = carryingValue * monthlyRate;
          butForMonthlyDep = butForCarryingValue * monthlyRate;
        } else if (method.contains('unit') || method.contains('uop') || method.contains('production')) {
          // Units of Production (UOP) Calculations driven by actual Usage logs matching required type
          final totalLifetimeUnits = asset.lifetimeUnits ?? 100000.0;
          final monthlyUsage = _sumUsageForPeriod(usageLogs, asset.id, periodStr, requiredUsageType);
          
          if (totalLifetimeUnits > 0) {
            monthlyDep = (asset.cost - currentSalvage) * (monthlyUsage / totalLifetimeUnits);
            butForMonthlyDep = (asset.cost - butForSalvage) * (monthlyUsage / totalLifetimeUnits);
          }
        }
      }

      // Safeguard: depreciation cannot reduce NBV below salvage value
      final remainingDepreciable = carryingValue - currentSalvage;
      if (remainingDepreciable <= 0.0) {
        monthlyDep = 0.0;
      } else {
        monthlyDep = monthlyDep.clamp(0.0, remainingDepreciable);
      }

      final butForRemainingDepreciable = butForCarryingValue - butForSalvage;
      if (butForRemainingDepreciable <= 0.0) {
        butForMonthlyDep = 0.0;
      } else {
        butForMonthlyDep = butForMonthlyDep.clamp(0.0, butForRemainingDepreciable);
      }

      carryingValue -= monthlyDep;
      accumulatedDepreciation += monthlyDep;

      butForCarryingValue -= butForMonthlyDep;

      // --- Apply Impairment Loss or Reversal (EAS 31 / IAS 36) ---
      if (monthlyImpairments.containsKey(periodStr)) {
        final monthImpairmentsList = monthlyImpairments[periodStr]!;
        for (var imp in monthImpairmentsList) {
          if (imp.isReversal) {
            // Reversal of impairment
            final recoverableAmount = imp.recoverableAmount;
            // Carrying amount write-up is capped at the But-For Carrying amount
            final targetNBV = math.min(recoverableAmount, butForCarryingValue);
            
            // Reversal amount = Target NBV - Current Carrying value
            final reversalAmount = (targetNBV - carryingValue).clamp(0.0, double.infinity);
            carryingValue += reversalAmount;
            
            // Reversals reduce accumulated depreciation/impairment accounts
            accumulatedDepreciation = (asset.cost - carryingValue).clamp(0.0, double.infinity);
          } else {
            // Impairment Write-down
            final carryingAmountPost = imp.recoverableAmount;
            if (carryingAmountPost < carryingValue) {
              carryingValue = carryingAmountPost;
              accumulatedDepreciation = (asset.cost - carryingValue).clamp(0.0, double.infinity);
            }
          }
        }
      }

      // Add log to schedule
      schedule.add(
        DepreciationPeriodLog(
          period: periodStr,
          monthlyDepreciation: double.parse(monthlyDep.toStringAsFixed(2)),
          accumulatedDepreciation: double.parse(accumulatedDepreciation.toStringAsFixed(2)),
          netBookValue: double.parse(carryingValue.toStringAsFixed(2)),
        ),
      );

      // Decrement remaining useful life months
      if (remainingUsefulLifeMonths > 0) {
        remainingUsefulLifeMonths--;
      }
      if (butForRemainingMonths > 0) {
        butForRemainingMonths--;
      }

      // Move to next month
      currentMonth = DateTime(currentMonth.year, currentMonth.month + 1, 1);
    }

    return schedule;
  }

  /// Calculates accumulated depreciation up to the current date.
  static double calculateAccumulatedDepreciation({
    required AssetEntity asset,
    required List<ChangeEstimateEntity> changeEstimates,
    required List<ImpairmentEntity> impairments,
    required List<UsageLogEntity> usageLogs,
    double capitalizationThreshold = 5000.0,
    DateTime? toDate,
  }) {
    final list = calculateSchedule(
      asset: asset,
      changeEstimates: changeEstimates,
      impairments: impairments,
      usageLogs: usageLogs,
      capitalizationThreshold: capitalizationThreshold,
      toDate: toDate,
    );
    if (list.isEmpty) return 0.0;
    return list.last.accumulatedDepreciation;
  }

  /// Helper to map asset categories to target operational usage log types
  static String _getRequiredUsageType(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('generator')) {
      return 'RUNNING_HOURS';
    } else if (cat.contains('machinery')) {
      return 'PRODUCTION_UNITS';
    } else if (cat.contains('vehicle')) {
      return 'METER_READINGS';
    }
    return 'PRODUCTION_UNITS';
  }

  /// Sums actual usage log readings for a specific asset during a monthly period matching the required usage type
  static double _sumUsageForPeriod(
    List<UsageLogEntity> usageLogs,
    String assetId,
    String periodStr, // "yyyy-MM"
    String targetUsageType,
  ) {
    double total = 0.0;
    for (var log in usageLogs) {
      if (log.assetId == assetId && log.type.toUpperCase() == targetUsageType.toUpperCase()) {
        final logDate = parseDate(log.readingDate);
        final logPeriod = formatPeriod(logDate);
        if (logPeriod == periodStr) {
          total += log.value;
        }
      }
    }
    return total;
  }
}
