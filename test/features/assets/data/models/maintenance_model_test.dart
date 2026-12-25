import 'package:flutter_test/flutter_test.dart';
import 'package:assets_management/features/assets/data/models/maintenance_model.dart';
import 'package:assets_management/features/assets/domain/entities/maintenance_entity.dart';

void main() {
  const tMaintenanceModel = MaintenanceModel(
    id: 'm1',
    assetCode: 'AST-01',
    maintenanceDate: '12/12/2022',
    technicianId: 'tech_1',
    cost: 150.0,
    details: 'Replaced conveyor belt',
    organizationId: 'org_1',
    workspaceId: 'ws_1',
    lastModifiedTimestamp: 12345678,
  );

  test('should be a subclass of MaintenanceEntity', () {
    expect(tMaintenanceModel, isA<MaintenanceEntity>());
  });

  group('fromJson', () {
    test('should return a valid model from JSON', () {
      final Map<String, dynamic> jsonMap = {
        'id': 'm1',
        'assetCode': 'AST-01',
        'maintenanceDate': '12/12/2022',
        'technicianId': 'tech_1',
        'cost': 150.0,
        'details': 'Replaced conveyor belt',
        'organizationId': 'org_1',
        'workspaceId': 'ws_1',
        'last_modified_timestamp': 12345678,
      };

      final result = MaintenanceModel.fromJson(jsonMap);

      expect(result, equals(tMaintenanceModel));
    });
  });

  group('toJson', () {
    test('should return a JSON map containing proper data', () {
      final result = tMaintenanceModel.toJson();

      final expectedMap = {
        'id': 'm1',
        'assetCode': 'AST-01',
        'maintenanceDate': '12/12/2022',
        'technicianId': 'tech_1',
        'cost': 150.0,
        'details': 'Replaced conveyor belt',
        'organizationId': 'org_1',
        'workspaceId': 'ws_1',
        'last_modified_timestamp': 12345678,
      };

      expect(result, equals(expectedMap));
    });
  });

  group('fromEntity', () {
    test('should return a valid model from entity', () {
      const tEntity = MaintenanceEntity(
        id: 'm1',
        assetCode: 'AST-01',
        maintenanceDate: '12/12/2022',
        technicianId: 'tech_1',
        cost: 150.0,
        details: 'Replaced conveyor belt',
        organizationId: 'org_1',
        workspaceId: 'ws_1',
        lastModifiedTimestamp: 12345678,
      );

      final result = MaintenanceModel.fromEntity(tEntity);

      expect(result, equals(tMaintenanceModel));
    });
  });
}
