import 'package:equatable/equatable.dart';

class AuditLogEntity extends Equatable {
  const AuditLogEntity({
    required this.id,
    required this.userId,
    required this.action,
    required this.timestamp,
    required this.details,
    this.entityId,
    this.entityType,
    this.oldValues,
    this.newValues,
    required this.organizationId,
    required this.workspaceId,
    this.lastModifiedTimestamp,
  });

  final String id;
  final String userId;
  final String action;
  final int timestamp;
  final String details;
  final String? entityId;
  final String? entityType;
  final Map<String, dynamic>? oldValues;
  final Map<String, dynamic>? newValues;
  final String organizationId;
  final String workspaceId;
  final int? lastModifiedTimestamp;

  @override
  List<Object?> get props => [
        id,
        userId,
        action,
        timestamp,
        details,
        entityId,
        entityType,
        oldValues,
        newValues,
        organizationId,
        workspaceId,
        lastModifiedTimestamp,
      ];
}
