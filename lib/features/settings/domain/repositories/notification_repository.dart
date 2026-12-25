import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/notification_entity.dart';

abstract class NotificationRepository {
  Future<Either<Failure, List<NotificationEntity>>> getNotifications(String orgId, String workspaceId);
  Future<Either<Failure, void>> markAsRead(String id);
  Future<Either<Failure, void>> deleteNotification(String id);
  Future<Either<Failure, void>> addNotification(NotificationEntity notification);
}
