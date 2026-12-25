import 'package:equatable/equatable.dart';

class MaintenanceEntity extends Equatable {
  const MaintenanceEntity({
    required this.id,
    required this.assetCode,
    required this.maintenanceDate,
    required this.technicianId,
    required this.cost,
    required this.details,
    required this.organizationId,
    required this.workspaceId,
    this.lastModifiedTimestamp,
  });

  final String id;
  final String assetCode;
  final String maintenanceDate; // String formatting to match simple date formats in the app
  final String technicianId;
  final double cost;
  final String details;
  final String organizationId;
  final String workspaceId;
  final int? lastModifiedTimestamp;

  @override
  List<Object?> get props => [
        id,
        assetCode,
        maintenanceDate,
        technicianId,
        cost,
        details,
        organizationId,
        workspaceId,
        lastModifiedTimestamp,
      ];
}
