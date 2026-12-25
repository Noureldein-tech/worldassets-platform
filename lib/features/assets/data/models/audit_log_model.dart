import '../../domain/entities/audit_log_entity.dart';

class AuditLogModel extends AuditLogEntity {
  const AuditLogModel({
    required super.id,
    required super.userId,
    required super.action,
    required super.timestamp,
    required super.details,
    super.entityId,
    super.entityType,
    super.oldValues,
    super.newValues,
    required super.organizationId,
    required super.workspaceId,
    super.lastModifiedTimestamp,
  });

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String,
      userId: json['userId'] as String,
      action: json['action'] as String,
      timestamp: json['timestamp'] as int,
      details: json['details'] as String,
      entityId: json['entityId'] as String?,
      entityType: json['entityType'] as String?,
      oldValues: json['oldValues'] as Map<String, dynamic>?,
      newValues: json['newValues'] as Map<String, dynamic>?,
      organizationId: json['organizationId'] as String,
      workspaceId: json['workspaceId'] as String,
      lastModifiedTimestamp: json['last_modified_timestamp'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'action': action,
      'timestamp': timestamp,
      'details': details,
      'entityId': entityId,
      'entityType': entityType,
      'oldValues': oldValues,
      'newValues': newValues,
      'organizationId': organizationId,
      'workspaceId': workspaceId,
      'last_modified_timestamp': lastModifiedTimestamp,
    };
  }

  factory AuditLogModel.fromEntity(AuditLogEntity entity) {
    return AuditLogModel(
      id: entity.id,
      userId: entity.userId,
      action: entity.action,
      timestamp: entity.timestamp,
      details: entity.details,
      entityId: entity.entityId,
      entityType: entity.entityType,
      oldValues: entity.oldValues,
      newValues: entity.newValues,
      organizationId: entity.organizationId,
      workspaceId: entity.workspaceId,
      lastModifiedTimestamp: entity.lastModifiedTimestamp,
    );
  }
}
