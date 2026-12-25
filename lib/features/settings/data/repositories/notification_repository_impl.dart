import 'package:dartz/dartz.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';


import '../../../../core/error/failures.dart';
import '../../../../core/services/sync/sync_manager.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notification_repository.dart';
import '../models/notification_model.dart';
import 'package:assets_management/core/database/models/sync_mutation_model.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final FirebaseFirestore firestore;
  final Box notificationsBox;
  final SyncManager syncManager;
  final Connectivity connectivity;

  NotificationRepositoryImpl({
    required this.firestore,
    required this.notificationsBox,
    required this.syncManager,
    Connectivity? connectivity,
  }) : connectivity = connectivity ?? Connectivity();

  @override
  Future<Either<Failure, List<NotificationEntity>>> getNotifications(
    String orgId,
    String workspaceId,
  ) async {
    try {
      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = !connectivityResult.contains(ConnectivityResult.none);

      if (isOnline) {
        final query = await firestore
            .collection('notifications')
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get()
            .timeout(const Duration(seconds: 4));

        for (final doc in query.docs) {
          final model = NotificationModel.fromJson(doc.data());
          await notificationsBox.put(model.id, model.toJson());
        }
      }

      // Run dynamic alert generator to create persistent real notification records
      await _generateRealNotifications(orgId, workspaceId);

      // Read all matching notifications from local box
      final List<NotificationEntity> list = [];
      for (final key in notificationsBox.keys) {
        final map = notificationsBox.get(key);
        if (map != null) {
          final model = NotificationModel.fromJson(Map<String, dynamic>.from(map as Map));
          if (model.organizationId == orgId && model.workspaceId == workspaceId) {
            list.add(model);
          }
        }
      }

      // Sort by timestamp descending
      list.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      return Right(list);
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getNotifications(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markAsRead(String id) async {
    try {
      final cachedMap = notificationsBox.get(id) as Map?;
      if (cachedMap != null) {
        final updatedMap = Map<String, dynamic>.from(cachedMap);
        updatedMap['isRead'] = true;
        await notificationsBox.put(id, updatedMap);

        await syncManager.queueMutation(
          action: 'UPDATE',
          collection: 'notifications',
          documentId: id,
          payload: updatedMap,
        );
      }
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteNotification(String id) async {
    try {
      await notificationsBox.delete(id);

      await syncManager.queueMutation(
        action: 'DELETE',
        collection: 'notifications',
        documentId: id,
        payload: {},
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addNotification(NotificationEntity notification) async {
    try {
      final model = NotificationModel.fromEntity(notification);
      final json = model.toJson();

      await notificationsBox.put(notification.id, json);

      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'notifications',
        documentId: notification.id,
        payload: json,
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  Future<void> _generateRealNotifications(String orgId, String workspaceId) async {
    final now = DateTime.now();

    // 1. Scan Assets for Ghost assets and useful life expiration
    final assetsBox = Hive.box('assets_box');
    for (final key in assetsBox.keys) {
      final assetMap = assetsBox.get(key) as Map?;
      if (assetMap != null) {
        final assetId = assetMap['id'] as String? ?? '';
        final assetOrgId = assetMap['organizationId'] as String? ?? '';
        final assetWsId = assetMap['workspaceId'] as String? ?? '';
        final assetName = assetMap['name'] as String? ?? 'Asset';
        final ghostFlag = assetMap['ghostFlag'] as bool? ?? false;
        final status = assetMap['status'] as String? ?? 'active';

        if (assetOrgId != orgId || assetWsId != workspaceId) continue;

        // A. Ghost asset reminder
        if (ghostFlag) {
          final notifId = 'ghost_$assetId';
          if (!notificationsBox.containsKey(notifId)) {
            final notif = NotificationEntity(
              id: notifId,
              title: 'Ghost Asset Alert',
              message: 'Asset "$assetName" is marked as a ghost asset and requires verification.',
              type: 'verification',
              timestamp: now.subtract(const Duration(hours: 1)),
              isRead: false,
              organizationId: orgId,
              workspaceId: workspaceId,
            );
            await addNotification(notif);
          }
        }

        // B. Expiry check
        final inServiceStr = assetMap['inServiceDate'] as String? ?? '';
        final usefulLife = (assetMap['usefulLifeYears'] as num?)?.toInt() ?? 0;
        if (inServiceStr.isNotEmpty && usefulLife > 0 && status != 'disposed') {
          try {
            final inServiceDate = DateTime.parse(inServiceStr);
            final expiryDate = DateTime(inServiceDate.year + usefulLife, inServiceDate.month, inServiceDate.day);
            final difference = expiryDate.difference(now).inDays;

            if (difference <= 30) {
              final notifId = 'expiry_$assetId';
              if (!notificationsBox.containsKey(notifId)) {
                final message = difference < 0
                    ? 'Asset "$assetName" has exceeded its useful life.'
                    : 'Asset "$assetName" is nearing useful life expiration on ${expiryDate.toIso8601String().split('T')[0]}.';

                final notif = NotificationEntity(
                  id: notifId,
                  title: 'Useful Life Expiry Alert',
                  message: message,
                  type: 'warranty',
                  timestamp: now,
                  isRead: false,
                  organizationId: orgId,
                  workspaceId: workspaceId,
                );
                await addNotification(notif);
              }
            }
          } catch (_) {}
        }
      }
    }

    // 2. Scan Maintenance tasks
    final maintenanceBox = Hive.box('maintenance_box');
    for (final key in maintenanceBox.keys) {
      final maintMap = maintenanceBox.get(key) as Map?;
      if (maintMap != null) {
        final maintId = maintMap['id'] as String? ?? '';
        final maintOrgId = maintMap['organizationId'] as String? ?? '';
        final maintWsId = maintMap['workspaceId'] as String? ?? '';
        final taskName = maintMap['taskName'] as String? ?? 'Inspection';
        final assetName = maintMap['assetName'] as String? ?? 'Asset';
        final status = maintMap['status'] as String? ?? 'pending';

        if (maintOrgId != orgId || maintWsId != workspaceId) continue;

        if (status == 'scheduled' || status == 'pending') {
          final notifId = 'maint_$maintId';
          if (!notificationsBox.containsKey(notifId)) {
            final notif = NotificationEntity(
              id: notifId,
              title: 'Scheduled Maintenance Reminder',
              message: 'Maintenance task "$taskName" is scheduled for "$assetName".',
              type: 'maintenance',
              timestamp: now.subtract(const Duration(minutes: 30)),
              isRead: false,
              organizationId: orgId,
              workspaceId: workspaceId,
            );
            await addNotification(notif);
          }
        }
      }
    }

    // 3. Scan Impairments
    final impairmentsBox = Hive.box('impairments_box');
    for (final key in impairmentsBox.keys) {
      final impMap = impairmentsBox.get(key) as Map?;
      if (impMap != null) {
        final impId = impMap['id'] as String? ?? '';
        final impOrgId = impMap['organizationId'] as String? ?? '';
        final impWsId = impMap['workspaceId'] as String? ?? '';
        final reason = impMap['reason'] as String? ?? 'Impairment';
        final recoveredValue = (impMap['recoveredValue'] as num?)?.toDouble() ?? 0.0;

        if (impOrgId != orgId || impWsId != workspaceId) continue;

        final notifId = 'impairment_$impId';
        if (!notificationsBox.containsKey(notifId)) {
          final notif = NotificationEntity(
            id: notifId,
            title: 'Asset Impairment Alert',
            message: 'An impairment was recorded with reason: "$reason". Recovered value: $recoveredValue.',
            type: 'impairment',
            timestamp: now.subtract(const Duration(hours: 2)),
            isRead: false,
            organizationId: orgId,
            workspaceId: workspaceId,
          );
          await addNotification(notif);
        }
      }
    }

    // 4. Scan Sync queue status
    final syncQueue = Hive.box<SyncMutation>('sync_queue_box');
    if (syncQueue.isNotEmpty) {
      final notifId = 'sync_status_pending';
      if (!notificationsBox.containsKey(notifId)) {
        final notif = NotificationEntity(
          id: notifId,
          title: 'Offline Changes Pending Sync',
          message: 'There are ${syncQueue.length} offline changes queued and waiting to sync.',
          type: 'sync',
          timestamp: now,
          isRead: false,
          organizationId: orgId,
          workspaceId: workspaceId,
        );
        await addNotification(notif);
      }
    }
  }
}
