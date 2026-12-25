import 'package:equatable/equatable.dart';

class NotificationEntity extends Equatable {
  const NotificationEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.timestamp,
    required this.isRead,
    required this.organizationId,
    required this.workspaceId,
  });

  final String id;
  final String title;
  final String message;
  final String type; // maintenance, warranty, impairment, verification, sync, general
  final DateTime timestamp;
  final bool isRead;
  final String organizationId;
  final String workspaceId;

  @override
  List<Object?> get props => [
        id,
        title,
        message,
        type,
        timestamp,
        isRead,
        organizationId,
        workspaceId,
      ];
}
