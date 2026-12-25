import '../../domain/entities/usage_log_entity.dart';

class UsageLogModel extends UsageLogEntity {
  const UsageLogModel({
    required super.id,
    required super.assetId,
    required super.readingDate,
    required super.value,
    required super.type,
    required super.recordedBy,
    required super.organizationId,
    required super.workspaceId,
    super.lastModifiedTimestamp,
  });

  factory UsageLogModel.fromJson(Map<String, dynamic> json) {
    return UsageLogModel(
      id: json['id'] as String,
      assetId: json['assetId'] as String,
      readingDate: json['readingDate'] as String,
      value: (json['value'] as num).toDouble(),
      type: json['type'] as String,
      recordedBy: json['recordedBy'] as String,
      organizationId: json['organizationId'] as String,
      workspaceId: json['workspaceId'] as String,
      lastModifiedTimestamp: json['last_modified_timestamp'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'assetId': assetId,
      'readingDate': readingDate,
      'value': value,
      'type': type,
      'recordedBy': recordedBy,
      'organizationId': organizationId,
      'workspaceId': workspaceId,
      'last_modified_timestamp': lastModifiedTimestamp,
    };
  }

  factory UsageLogModel.fromEntity(UsageLogEntity entity) {
    return UsageLogModel(
      id: entity.id,
      assetId: entity.assetId,
      readingDate: entity.readingDate,
      value: entity.value,
      type: entity.type,
      recordedBy: entity.recordedBy,
      organizationId: entity.organizationId,
      workspaceId: entity.workspaceId,
      lastModifiedTimestamp: entity.lastModifiedTimestamp,
    );
  }
}
