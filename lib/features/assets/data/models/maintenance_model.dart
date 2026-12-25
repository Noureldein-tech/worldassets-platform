import '../../domain/entities/maintenance_entity.dart';

class MaintenanceModel extends MaintenanceEntity {
  const MaintenanceModel({
    required super.id,
    required super.assetCode,
    required super.maintenanceDate,
    required super.technicianId,
    required super.cost,
    required super.details,
    required super.organizationId,
    required super.workspaceId,
    super.lastModifiedTimestamp,
  });

  factory MaintenanceModel.fromJson(Map<String, dynamic> json) {
    return MaintenanceModel(
      id: json['id'] as String,
      assetCode: json['assetCode'] as String,
      maintenanceDate: json['maintenanceDate'] as String,
      technicianId: json['technicianId'] as String,
      cost: (json['cost'] as num).toDouble(),
      details: json['details'] as String? ?? '',
      organizationId: json['organizationId'] as String? ?? 'default_org',
      workspaceId: json['workspaceId'] as String? ?? 'default_workspace',
      lastModifiedTimestamp: json['last_modified_timestamp'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'assetCode': assetCode,
      'maintenanceDate': maintenanceDate,
      'technicianId': technicianId,
      'cost': cost,
      'details': details,
      'organizationId': organizationId,
      'workspaceId': workspaceId,
      'last_modified_timestamp': lastModifiedTimestamp,
    };
  }

  factory MaintenanceModel.fromEntity(MaintenanceEntity entity) {
    return MaintenanceModel(
      id: entity.id,
      assetCode: entity.assetCode,
      maintenanceDate: entity.maintenanceDate,
      technicianId: entity.technicianId,
      cost: entity.cost,
      details: entity.details,
      organizationId: entity.organizationId,
      workspaceId: entity.workspaceId,
      lastModifiedTimestamp: entity.lastModifiedTimestamp,
    );
  }
}
