import 'package:flutter_test/flutter_test.dart';
import 'package:assets_management/features/assets/domain/entities/asset_entity.dart';
import 'package:assets_management/features/assets/domain/entities/change_estimate_entity.dart';
import 'package:assets_management/features/assets/domain/entities/impairment_entity.dart';
import 'package:assets_management/features/assets/domain/entities/usage_log_entity.dart';
import 'package:assets_management/features/assets/domain/utils/depreciation_engine.dart';

void main() {
  group('DepreciationEngine Tests', () {
    const defaultAsset = AssetEntity(
      id: 'ast_1',
      assetCode: 'AST-100',
      name: 'Test Asset',
      category: 'IT Equipment',
      categoryId: 'it_equipment',
      cost: 10000.0,
      salvageValue: 1000.0,
      acquiredAt: '01/01/2026',
      inServiceDate: '01/01/2026',
      usefulLifeYears: 5,
      depreciationMethod: 'Straight-line',
      status: 'Active',
      organizationId: 'org_1',
      workspaceId: 'ws_1',
    );

    test('should expense immediately if below capitalization threshold', () {
      // cost 4000 is < threshold 5000
      final result = DepreciationEngine.calculateSchedule(
        asset: defaultAsset.copyWithCost(4000.0),
        changeEstimates: const [],
        impairments: const [],
        usageLogs: const [],
        capitalizationThreshold: 5000.0,
        toDate: DateTime(2026, 3, 1),
      );

      expect(result.length, equals(1));
      expect(result.first.monthlyDepreciation, equals(4000.0));
      expect(result.first.netBookValue, equals(0.0));
    });

    test('should not depreciate Land category', () {
      final landAsset = AssetEntity(
        id: 'ast_land',
        assetCode: 'AST-LAND',
        name: 'Plot A',
        category: 'Land',
        categoryId: 'land',
        cost: 100000.0,
        salvageValue: 100000.0,
        acquiredAt: '01/01/2026',
        inServiceDate: '01/01/2026',
        usefulLifeYears: 99,
        depreciationMethod: 'Straight-line',
        status: 'Active',
        organizationId: 'org_1',
        workspaceId: 'ws_1',
      );

      final result = DepreciationEngine.calculateSchedule(
        asset: landAsset,
        changeEstimates: const [],
        impairments: const [],
        usageLogs: const [],
        toDate: DateTime(2026, 12, 1),
      );

      // Monthly depreciation should be 0 for all 12 periods
      expect(result.length, equals(12));
      for (var log in result) {
        expect(log.monthlyDepreciation, equals(0.0));
        expect(log.netBookValue, equals(100000.0));
      }
    });

    test('should calculate correct monthly Straight-Line depreciation', () {
      // (10000 cost - 1000 salvage) / 60 months = 150 per month
      final result = DepreciationEngine.calculateSchedule(
        asset: defaultAsset,
        changeEstimates: const [],
        impairments: const [],
        usageLogs: const [],
        toDate: DateTime(2026, 3, 1),
      );

      expect(result.length, equals(3));
      expect(result[0].period, equals('2026-01'));
      expect(result[0].monthlyDepreciation, equals(150.0));
      expect(result[0].accumulatedDepreciation, equals(150.0));
      expect(result[0].netBookValue, equals(9850.0));

      expect(result[2].period, equals('2026-03'));
      expect(result[2].monthlyDepreciation, equals(150.0));
      expect(result[2].accumulatedDepreciation, equals(450.0));
      expect(result[2].netBookValue, equals(9550.0));
    });

    test('should calculate DDB and cap NBV at salvage value', () {
      // Cost 1000, salvage 800, useful life 5 yrs. Rate = 2/5 = 0.4 annually. Monthly rate = 0.4/12 = 0.03333
      // Month 1: 1000 * 0.0333 = 33.33 -> Carrying value becomes 966.67.
      // But salvage is 800. So depreciable base is 200 max.
      // Let's test with a small useful life to trigger salvage cap quickly:
      final ddbAsset = AssetEntity(
        id: 'ast_ddb',
        assetCode: 'AST-DDB',
        name: 'DDB Asset',
        category: 'Machinery',
        categoryId: 'machinery',
        cost: 1000.0,
        salvageValue: 900.0,
        acquiredAt: '01/01/2026',
        inServiceDate: '01/01/2026',
        usefulLifeYears: 1, // Rate = 200% annually -> 2.0. Monthly rate = 2.0 / 12 = 0.1667
        depreciationMethod: 'Double declining balance',
        status: 'Active',
        organizationId: 'org_1',
        workspaceId: 'ws_1',
      );

      final result = DepreciationEngine.calculateSchedule(
        asset: ddbAsset,
        changeEstimates: const [],
        impairments: const [],
        usageLogs: const [],
        capitalizationThreshold: 500.0,
        toDate: DateTime(2026, 3, 1),
      );

      // Month 1: NBV = 1000. Dep = 1000 * 0.1667 = 166.7 -> Capped at 1000 - 900 = 100.
      expect(result[0].monthlyDepreciation, equals(100.0));
      expect(result[0].netBookValue, equals(900.0));
      
      // Month 2: Dep = 0 since carrying value is already at salvage value
      expect(result[1].monthlyDepreciation, equals(0.0));
      expect(result[1].netBookValue, equals(900.0));
    });

    test('should calculate Units of Production (UOP) driven by usage logs matching metric type', () {
      final uopAsset = AssetEntity(
        id: 'ast_uop',
        assetCode: 'AST-UOP',
        name: 'Generator',
        category: 'Generators',
        categoryId: 'generators',
        cost: 10000.0,
        salvageValue: 2000.0, // Depreciable cost = 8000
        acquiredAt: '01/01/2026',
        inServiceDate: '01/01/2026',
        usefulLifeYears: 5,
        depreciationMethod: 'Units of Production',
        lifetimeUnits: 10000.0,
        usageType: 'RUNNING_HOURS',
        status: 'Active',
        organizationId: 'org_1',
        workspaceId: 'ws_1',
      );

      final logs = [
        const UsageLogEntity(
          id: 'log1',
          assetId: 'ast_uop',
          readingDate: '15/01/2026',
          value: 100.0, // 100 hours in Jan
          type: 'RUNNING_HOURS',
          recordedBy: 'tech',
          organizationId: 'org_1',
          workspaceId: 'ws_1',
        ),
        const UsageLogEntity(
          id: 'log2',
          assetId: 'ast_uop',
          readingDate: '20/01/2026',
          value: 150.0, // another 150 hours in Jan (Total Jan = 250)
          type: 'RUNNING_HOURS',
          recordedBy: 'tech',
          organizationId: 'org_1',
          workspaceId: 'ws_1',
        ),
        const UsageLogEntity(
          id: 'log3',
          assetId: 'ast_uop',
          readingDate: '05/02/2026',
          value: 300.0, // 300 hours in Feb
          type: 'RUNNING_HOURS',
          recordedBy: 'tech',
          organizationId: 'org_1',
          workspaceId: 'ws_1',
        ),
        const UsageLogEntity(
          id: 'log4',
          assetId: 'ast_uop',
          readingDate: '10/02/2026',
          value: 50.0, // 50 units but type is PRODUCTION_UNITS -> should be ignored!
          type: 'PRODUCTION_UNITS',
          recordedBy: 'tech',
          organizationId: 'org_1',
          workspaceId: 'ws_1',
        ),
      ];

      final result = DepreciationEngine.calculateSchedule(
        asset: uopAsset,
        changeEstimates: const [],
        impairments: const [],
        usageLogs: logs,
        toDate: DateTime(2026, 2, 1),
      );

      // Jan: 250 units -> Dep = 8000 * 250 / 10000 = 200
      expect(result[0].period, equals('2026-01'));
      expect(result[0].monthlyDepreciation, equals(200.0));
      expect(result[0].netBookValue, equals(9800.0));

      // Feb: 300 units (log4 ignored) -> Dep = 8000 * 300 / 10000 = 240
      expect(result[1].period, equals('2026-02'));
      expect(result[1].monthlyDepreciation, equals(240.0));
      expect(result[1].netBookValue, equals(9560.0));
    });

    test('should handle prospective changes in estimate', () {
      final change = const ChangeEstimateEntity(
        id: 'chg_1',
        assetId: 'ast_1',
        changeDate: '01/02/2026',
        oldUsefulLifeYears: 5,
        newUsefulLifeYears: 2, // remaining life shortened to 2 years (24 months) from Feb
        oldSalvageValue: 1000.0,
        newSalvageValue: 500.0, // salvage value reduced to 500
        rationale: 'Review life expectancy',
        organizationId: 'org_1',
        workspaceId: 'ws_1',
      );

      final result = DepreciationEngine.calculateSchedule(
        asset: defaultAsset,
        changeEstimates: [change],
        impairments: const [],
        usageLogs: const [],
        toDate: DateTime(2026, 3, 1),
      );

      // Month 1 (Jan): standard dep = (10000 - 1000)/60 = 150. NBV end of Jan = 9850.
      expect(result[0].period, equals('2026-01'));
      expect(result[0].monthlyDepreciation, equals(150.0));
      expect(result[0].netBookValue, equals(9850.0));

      // Month 2 (Feb): Change estimate becomes active.
      // Depreciable base = Previous NBV (9850) - new Salvage (500) = 9350.
      // Remaining life = 2 years = 24 months.
      // Monthly dep = 9350 / 24 = 389.58
      expect(result[1].period, equals('2026-02'));
      expect(result[1].monthlyDepreciation, equals(389.58));
      expect(result[1].netBookValue, equals(9460.42));

      // Month 3 (Mar): dep remains 389.58
      expect(result[2].period, equals('2026-03'));
      expect(result[2].monthlyDepreciation, equals(389.58));
    });

    test('should apply impairment write-downs and enforce impairment reversal cap', () {
      final impairment = const ImpairmentEntity(
        id: 'imp_1',
        assetId: 'ast_1',
        assessmentDate: '01/02/2026',
        valueInUse: 6000.0,
        fairValueLessCosts: 5500.0,
        carryingAmount: 9850.0,
        recoverableAmount: 6000.0, // recoverable is max(viu, fvlc) = 6000
        impairmentLoss: 3850.0,
        isReversal: false,
        organizationId: 'org_1',
        workspaceId: 'ws_1',
      );

      final reversal = const ImpairmentEntity(
        id: 'imp_2',
        assetId: 'ast_1',
        assessmentDate: '01/03/2026',
        valueInUse: 12000.0, // revaluation / recovery indicators active
        fairValueLessCosts: 11000.0,
        carryingAmount: 5894.92,
        recoverableAmount: 12000.0,
        impairmentLoss: 0.0,
        isReversal: true, // reversal!
        organizationId: 'org_1',
        workspaceId: 'ws_1',
      );

      final result = DepreciationEngine.calculateSchedule(
        asset: defaultAsset,
        changeEstimates: const [],
        impairments: [impairment, reversal],
        usageLogs: const [],
        toDate: DateTime(2026, 3, 1),
      );

      // Month 1 (Jan): standard dep = 150. NBV end of Jan = 9850.
      expect(result[0].netBookValue, equals(9850.0));

      // Month 2 (Feb): Impairment written down to 6000.
      // Dep calculation for Feb (before impairment check): (9850 - 1000)/59 = 150.
      // NBV before impairment = 9700.
      // written down to 6000.
      expect(result[1].period, equals('2026-02'));
      expect(result[1].netBookValue, equals(6000.0));

      // Month 3 (Mar): Reversal tested. Recoverable is 12000.
      // But-for NBV (if no impairment had ever occurred):
      // Month 1 = 9850, Month 2 = 9700, Month 3 dep = 150 -> But-for NBV = 9550.
      // Reversal revalued NBV is capped at But-For NBV (9550) instead of 12000!
      // Feb end carrying was 6000. Remaining life is 58 months.
      // Dep calculation for Mar (before reversal): (6000 - 1000)/58 = 86.21.
      // NBV before reversal = 5913.79.
      // Reversal write-up to 12000 capped at But-For NBV (9550).
      expect(result[2].period, equals('2026-03'));
      expect(result[2].netBookValue, equals(9550.0));
    });
  });
}

// Simple extension helper for test readability
extension on AssetEntity {
  AssetEntity copyWithCost(double newCost) {
    return AssetEntity(
      id: id,
      assetCode: assetCode,
      name: name,
      category: category,
      categoryId: categoryId,
      cost: newCost,
      salvageValue: salvageValue,
      acquiredAt: acquiredAt,
      inServiceDate: inServiceDate,
      usefulLifeYears: usefulLifeYears,
      depreciationMethod: depreciationMethod,
      status: status,
      organizationId: organizationId,
      workspaceId: workspaceId,
      lifetimeUnits: lifetimeUnits,
      usageType: usageType,
    );
  }
}
