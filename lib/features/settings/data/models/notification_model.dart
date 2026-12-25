import '../../domain/entities/notification_entity.dart';

class NotificationModel extends NotificationEntity {
  const NotificationModel({
    required super.id,
    required super.title,
    required super.message,
    required super.type,
    required super.timestamp,
    required super.isRead,
    required super.organizationId,
    required super.workspaceId,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      type: json['type'] as String? ?? 'general',
      timestamp: json['timestamp'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int)
          : DateTime.now(),
      isRead: json['isRead'] as bool? ?? false,
      organizationId: json['organizationId'] as String? ?? 'default_org',
      workspaceId: json['workspaceId'] as String? ?? 'default_workspace',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'isRead': isRead,
      'organizationId': organizationId,
      'workspaceId': workspaceId,
    };
  }

  static NotificationModel fromEntity(NotificationEntity entity) {
    return NotificationModel(
      id: entity.id,
      title: entity.title,
      message: entity.message,
      type: entity.type,
      timestamp: entity.timestamp,
      isRead: entity.isRead,
      organizationId: entity.organizationId,
      workspaceId: entity.workspaceId,
    );
  }
}
