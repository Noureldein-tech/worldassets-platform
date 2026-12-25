import 'package:equatable/equatable.dart';

class UsageLogEntity extends Equatable {
  const UsageLogEntity({
    required this.id,
    required this.assetId,
    required this.readingDate,
    required this.value,
    required this.type,
    required this.recordedBy,
    required this.organizationId,
    required this.workspaceId,
    this.lastModifiedTimestamp,
  });

  final String id;
  final String assetId;
  final String readingDate;
  final double value;
  final String type; // e.g. RUNNING_HOURS, PRODUCTION_UNITS, METER_READINGS
  final String recordedBy;
  final String organizationId;
  final String workspaceId;
  final int? lastModifiedTimestamp;

  @override
  List<Object?> get props => [
        id,
        assetId,
        readingDate,
        value,
        type,
        recordedBy,
        organizationId,
        workspaceId,
        lastModifiedTimestamp,
      ];
}
