import 'package:dartz/dartz.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hive/hive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/services/sync/sync_manager.dart';
import '../../domain/entities/asset_entity.dart';
import '../../domain/repositories/assets_repository.dart';
import '../models/asset_model.dart';

import '../../domain/entities/maintenance_entity.dart';
import '../../domain/entities/audit_log_entity.dart';
import '../models/maintenance_model.dart';
import '../models/audit_log_model.dart';

import '../../domain/entities/change_estimate_entity.dart';
import '../../domain/entities/impairment_entity.dart';
import '../../domain/entities/usage_log_entity.dart';
import '../models/change_estimate_model.dart';
import '../models/impairment_model.dart';
import '../models/usage_log_model.dart';

class AssetsRepositoryImpl implements AssetsRepository {
  final FirebaseFirestore firestore;
  final FirebaseAuth firebaseAuth;
  final Box assetsBox;
  final Box maintenanceBox;
  final Box auditLogsBox;
  final Box changeEstimatesBox;
  final Box impairmentsBox;
  final Box usageLogsBox;
  final SyncManager syncManager;
  final Connectivity connectivity;

  AssetsRepositoryImpl({
    required this.firestore,
    required this.firebaseAuth,
    required this.assetsBox,
    required this.maintenanceBox,
    required this.auditLogsBox,
    required this.changeEstimatesBox,
    required this.impairmentsBox,
    required this.usageLogsBox,
    required this.syncManager,
    Connectivity? connectivity,
  }) : connectivity = connectivity ?? Connectivity();

  Future<Map<String, String>> _getUserScope() async {
    final user = firebaseAuth.currentUser;
    if (user == null) {
      throw const ServerFailure('User not authenticated');
    }

    final box = Hive.box('settings_box');
    final cachedOrgId = box.get('current_user_orgId_${user.uid}') as String?;
    final cachedWorkspaceId = box.get('current_user_workspaceId_${user.uid}') as String?;
    if (cachedOrgId != null && cachedOrgId != 'default_org' &&
        cachedWorkspaceId != null && cachedWorkspaceId != 'default_workspace') {
      return {'orgId': cachedOrgId, 'workspaceId': cachedWorkspaceId};
    }

    String orgId = 'org_${user.uid}';
    String workspaceId = 'ws_${user.uid}';

    try {
      final userDoc = await firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists && userDoc.data() != null) {
        final docOrgId = userDoc.data()?['orgId'] as String?;
        orgId = (docOrgId != null && docOrgId != 'default_org') ? docOrgId : 'org_${user.uid}';
        final workspaceIds = userDoc.data()?['workspaceIds'] as List<dynamic>?;
        if (workspaceIds != null && workspaceIds.isNotEmpty) {
          final docWsId = workspaceIds.first as String;
          workspaceId = (docWsId != 'default_workspace') ? docWsId : 'ws_${user.uid}';
        }
      } else {
        // Auto-initialize missing user document for new user
        final defaultOrgId = 'org_${user.uid}';
        final defaultWorkspaceId = 'ws_${user.uid}';
        final resolved = {
          'id': user.uid,
          'email': user.email ?? '',
          'isEmailVerified': user.emailVerified,
          'orgId': defaultOrgId,
          'role': 'Technician',
          'workspaceIds': [defaultWorkspaceId],
          'passwordConfigured': true,
          'passwordPromptCompleted': true,
          'profileComplete': false
        };
        await firestore.collection('users').doc(user.uid).set(resolved);
        
        try {
          final orgRef = firestore.collection('organizations').doc(defaultOrgId);
          final orgDoc = await orgRef.get();
          if (!orgDoc.exists) {
            await orgRef.set({
              'id': defaultOrgId,
              'name': '',
              'industry': '',
              'location': '',
              'email': '',
              'phone': '',
              'logoUrl': '',
              'valuation': 0.0,
              'employeeCount': 1,
              'capitalizationThreshold': 5000.0,
              'currency': 'USD'
            });
          }
        } catch (_) {}
      }
    } catch (_) {
      try {
        final userDoc = await firestore.collection('users').doc(user.uid).get(const GetOptions(source: Source.cache));
        if (userDoc.exists && userDoc.data() != null) {
          orgId = userDoc.data()?['orgId'] as String? ?? 'org_${user.uid}';
          final workspaceIds = userDoc.data()?['workspaceIds'] as List<dynamic>?;
          if (workspaceIds != null && workspaceIds.isNotEmpty) {
            workspaceId = workspaceIds.first as String;
          }
        }
      } catch (_) {}
    }

    // Cache them for future calls
    await box.put('current_user_orgId_${user.uid}', orgId);
    await box.put('current_user_workspaceId_${user.uid}', workspaceId);

    return {'orgId': orgId, 'workspaceId': workspaceId};
  }

  @override
  Future<Either<Failure, List<AssetEntity>>> getAssets() async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final querySnapshot = await firestore
            .collection('assets')
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get();

        final List<AssetModel> remoteAssets = [];
        for (var doc in querySnapshot.docs) {
          remoteAssets.add(AssetModel.fromJson(doc.data()));
        }

        // Merge remote assets into local cache WITHOUT wiping it first.
        // This preserves locally-added assets that haven't been synced yet.
        for (var asset in remoteAssets) {
          await assetsBox.put(asset.id, asset.toJson());
        }

        // Build merged list: remote assets + any local-only assets not yet in Firestore
        final localData = assetsBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final List<AssetModel> allAssets =
            localData.map((e) => AssetModel.fromJson(e)).toList();
        final filtered = allAssets
            .where((e) => e.organizationId == orgId && e.workspaceId == workspaceId)
            .toList();

        return Right(filtered);
      } else {
        final cachedData = assetsBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final List<AssetModel> localAssets =
            cachedData.map((e) => AssetModel.fromJson(e)).toList();
        final filteredLocalAssets = localAssets
            .where((e) => e.organizationId == orgId && e.workspaceId == workspaceId)
            .toList();
        return Right(filteredLocalAssets);
      }
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getAssets(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addAsset(AssetEntity asset) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      // Use the asset's own orgId/workspaceId if they are valid; otherwise
      // fall back to the resolved user scope. Never reject a valid asset.
      final assetOrgId = (asset.organizationId.isNotEmpty &&
              asset.organizationId != 'default_org')
          ? asset.organizationId
          : orgId;
      final assetWsId = (asset.workspaceId.isNotEmpty &&
              asset.workspaceId != 'default_workspace')
          ? asset.workspaceId
          : workspaceId;

      // Build a corrected asset entity with guaranteed valid scope IDs
      final correctedAsset = AssetEntity(
        id: asset.id,
        assetCode: asset.assetCode,
        name: asset.name,
        category: asset.category,
        categoryId: asset.categoryId,
        cost: asset.cost,
        salvageValue: asset.salvageValue,
        acquiredAt: asset.acquiredAt,
        inServiceDate: asset.inServiceDate,
        usefulLifeYears: asset.usefulLifeYears,
        depreciationMethod: asset.depreciationMethod,
        locationId: asset.locationId,
        status: asset.status,
        parentAssetId: asset.parentAssetId,
        organizationId: assetOrgId,
        workspaceId: assetWsId,
        lifetimeUnits: asset.lifetimeUnits,
        usageType: asset.usageType,
        currency: asset.currency,
        departmentId: asset.departmentId,
        costCenterId: asset.costCenterId,
        stakeholderUserId: asset.stakeholderUserId,
        latitude: asset.latitude,
        longitude: asset.longitude,
        resolvedAddress: asset.resolvedAddress,
        primaryPhotoUrl: asset.primaryPhotoUrl,
        photoUrls: asset.photoUrls,
        lastVerifiedDate: asset.lastVerifiedDate,
        ghostFlag: asset.ghostFlag,
        qrIdentifier: asset.qrIdentifier,
      );

      final model = AssetModel.fromEntity(correctedAsset);
      final exists = assetsBox.containsKey(model.id);
      
      // Determine what type of update it is
      String action = exists ? 'ASSET_EDIT' : 'ASSET_CREATION';
      String details = exists 
          ? 'Asset "${correctedAsset.name}" (${correctedAsset.assetCode}) details updated.' 
          : 'Asset "${correctedAsset.name}" (${correctedAsset.assetCode}) created.';
          
      if (exists) {
        final existingMap = assetsBox.get(model.id);
        if (existingMap != null) {
          final map = Map<String, dynamic>.from(existingMap as Map);
          final oldStakeholderId = map['stakeholderUserId'] as String?;
          final oldStatus = map['status'] as String?;
          
          if (oldStatus != correctedAsset.status && correctedAsset.status == 'Disposed') {
            action = 'ASSET_DISPOSAL';
            details = 'Asset "${correctedAsset.name}" (${correctedAsset.assetCode}) retired and written off.';
          } else if (oldStakeholderId != correctedAsset.stakeholderUserId) {
            action = 'STAKEHOLDER_ASSIGNMENT';
            details = 'Stakeholder assigned/updated for asset "${correctedAsset.name}" (${correctedAsset.assetCode}).';
          }
        }
      }

      await assetsBox.put(model.id, model.toJson());

      await syncManager.queueMutation(
        action: exists ? 'UPDATE' : 'CREATE',
        collection: 'assets',
        documentId: model.id,
        payload: model.toJson(),
      );

      // Create and write audit log
      final now = DateTime.now();
      final user = firebaseAuth.currentUser;
      final auditLog = AuditLogModel(
        id: now.millisecondsSinceEpoch.toString(),
        userId: user?.uid ?? 'system',
        action: action,
        timestamp: now.millisecondsSinceEpoch,
        details: details,
        entityId: correctedAsset.id,
        entityType: 'Asset',
        organizationId: assetOrgId,
        workspaceId: assetWsId,
      );

      await auditLogsBox.put(auditLog.id, auditLog.toJson());
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'audit_logs',
        documentId: auditLog.id,
        payload: auditLog.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteAsset(String id) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final existingMap = assetsBox.get(id);
      String name = 'Unknown Asset';
      String assetCode = 'N/A';
      String assetOrgId = '';
      String assetWsId = '';
      if (existingMap != null) {
        final map = Map<String, dynamic>.from(existingMap as Map);
        name = map['name'] as String? ?? name;
        assetCode = map['assetCode'] as String? ?? assetCode;
        assetOrgId = map['organizationId'] as String? ?? assetOrgId;
        assetWsId = map['workspaceId'] as String? ?? assetWsId;
      }

      if (assetOrgId.isNotEmpty && assetOrgId != orgId) {
        return const Left(ServerFailure('Permission denied: Asset does not belong to your organization'));
      }

      await assetsBox.delete(id);

      await syncManager.queueMutation(
        action: 'DELETE',
        collection: 'assets',
        documentId: id,
        payload: const {},
      );

      // Create audit log for deletion
      final now = DateTime.now();
      final user = firebaseAuth.currentUser;
      final auditLog = AuditLogModel(
        id: now.millisecondsSinceEpoch.toString(),
        userId: user?.uid ?? 'system',
        action: 'ASSET_DELETION',
        timestamp: now.millisecondsSinceEpoch,
        details: 'Asset "$name" ($assetCode) deleted from system.',
        entityId: id,
        entityType: 'Asset',
        organizationId: orgId,
        workspaceId: workspaceId,
      );

      await auditLogsBox.put(auditLog.id, auditLog.toJson());
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'audit_logs',
        documentId: auditLog.id,
        payload: auditLog.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<MaintenanceEntity>>> getMaintenanceRecords(String assetCode) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final querySnapshot = await firestore
            .collection('maintenance')
            .where('assetCode', isEqualTo: assetCode)
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get();

        final List<MaintenanceModel> remoteRecords = [];
        for (var doc in querySnapshot.docs) {
          remoteRecords.add(MaintenanceModel.fromJson(doc.data()));
        }

        // Cache locally (using id as key)
        for (var record in remoteRecords) {
          await maintenanceBox.put(record.id, record.toJson());
        }

        return Right(remoteRecords);
      } else {
        final cachedData = maintenanceBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final List<MaintenanceModel> localRecords =
            cachedData.map((e) => MaintenanceModel.fromJson(e)).toList();
        
        // Filter locally by assetCode, organizationId, and workspaceId
        final filtered = localRecords
            .where((e) => e.assetCode == assetCode &&
                          e.organizationId == orgId &&
                          e.workspaceId == workspaceId)
            .toList();
        return Right(filtered);
      }
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getMaintenanceRecords(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addMaintenanceRecord(MaintenanceEntity record) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      if (record.organizationId != orgId || record.workspaceId != workspaceId) {
        return const Left(ServerFailure('Permission denied: Organization/workspace details do not match credentials'));
      }

      final model = MaintenanceModel.fromEntity(record);
      await maintenanceBox.put(model.id, model.toJson());

      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'maintenance',
        documentId: model.id,
        payload: model.toJson(),
      );

      // Auto-post audit log
      final now = DateTime.now();
      final user = firebaseAuth.currentUser;
      final auditLog = AuditLogModel(
        id: (now.millisecondsSinceEpoch + 1).toString(), // ensure unique key
        userId: user?.email ?? 'Technician',
        action: 'MAINTENANCE_CREATION',
        timestamp: now.millisecondsSinceEpoch,
        details: 'Maintenance log added for asset code "${record.assetCode}": ${record.details}. Cost: ${record.cost}',
        entityId: record.id,
        entityType: 'Maintenance',
        organizationId: orgId,
        workspaceId: workspaceId,
      );

      await auditLogsBox.put(auditLog.id, auditLog.toJson());
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'audit_logs',
        documentId: auditLog.id,
        payload: auditLog.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<AuditLogEntity>>> getAuditLogs(String assetId) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final querySnapshot = await firestore
            .collection('audit_logs')
            .where('entityId', isEqualTo: assetId)
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get();

        final List<AuditLogModel> remoteLogs = [];
        for (var doc in querySnapshot.docs) {
          remoteLogs.add(AuditLogModel.fromJson(doc.data()));
        }

        // Cache locally
        for (var log in remoteLogs) {
          await auditLogsBox.put(log.id, log.toJson());
        }

        return Right(remoteLogs);
      } else {
        final cachedData = auditLogsBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final List<AuditLogModel> localLogs =
            cachedData.map((e) => AuditLogModel.fromJson(e)).toList();
        
        final filtered = localLogs
            .where((e) => (e.entityId == assetId || e.id == assetId) &&
                          e.organizationId == orgId &&
                          e.workspaceId == workspaceId)
            .toList();
        return Right(filtered);
      }
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getAuditLogs(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addAuditLog(AuditLogEntity log) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      if (log.organizationId != orgId || log.workspaceId != workspaceId) {
        return const Left(ServerFailure('Permission denied: Organization/workspace details do not match credentials'));
      }

      final model = AuditLogModel.fromEntity(log);
      await auditLogsBox.put(model.id, model.toJson());

      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'audit_logs',
        documentId: model.id,
        payload: model.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<ChangeEstimateEntity>>> getChangeEstimates(String assetId) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final querySnapshot = await firestore
            .collection('change_estimates')
            .where('assetId', isEqualTo: assetId)
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get();

        final List<ChangeEstimateModel> remote = [];
        for (var doc in querySnapshot.docs) {
          remote.add(ChangeEstimateModel.fromJson(doc.data()));
        }

        for (var item in remote) {
          await changeEstimatesBox.put(item.id, item.toJson());
        }

        return Right(remote);
      } else {
        final cachedData = changeEstimatesBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final local = cachedData.map((e) => ChangeEstimateModel.fromJson(e)).toList();
        final filtered = local
            .where((e) => e.assetId == assetId &&
                          e.organizationId == orgId &&
                          e.workspaceId == workspaceId)
            .toList();
        return Right(filtered);
      }
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getChangeEstimates(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addChangeEstimate(ChangeEstimateEntity changeEstimate) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      if (changeEstimate.organizationId != orgId || changeEstimate.workspaceId != workspaceId) {
        return const Left(ServerFailure('Permission denied: Organization/workspace details do not match credentials'));
      }

      final model = ChangeEstimateModel.fromEntity(changeEstimate);
      await changeEstimatesBox.put(model.id, model.toJson());

      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'change_estimates',
        documentId: model.id,
        payload: model.toJson(),
      );

      // Auto-post audit log
      final now = DateTime.now();
      final user = firebaseAuth.currentUser;
      final auditLog = AuditLogModel(
        id: (now.millisecondsSinceEpoch + 2).toString(), // ensure unique key
        userId: user?.email ?? 'Accountant',
        action: 'CHANGE_ESTIMATE',
        timestamp: now.millisecondsSinceEpoch,
        details: 'Accounting estimate adjusted prospectively. Useful Life: ${changeEstimate.oldUsefulLifeYears} -> ${changeEstimate.newUsefulLifeYears} Years. Salvage Value: ${changeEstimate.oldSalvageValue} -> ${changeEstimate.newSalvageValue}. Rationale: ${changeEstimate.rationale}',
        entityId: changeEstimate.assetId,
        entityType: 'Asset',
        organizationId: orgId,
        workspaceId: workspaceId,
      );

      await auditLogsBox.put(auditLog.id, auditLog.toJson());
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'audit_logs',
        documentId: auditLog.id,
        payload: auditLog.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<ImpairmentEntity>>> getImpairments(String assetId) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final querySnapshot = await firestore
            .collection('impairments')
            .where('assetId', isEqualTo: assetId)
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get();

        final List<ImpairmentModel> remote = [];
        for (var doc in querySnapshot.docs) {
          remote.add(ImpairmentModel.fromJson(doc.data()));
        }

        for (var item in remote) {
          await impairmentsBox.put(item.id, item.toJson());
        }

        return Right(remote);
      } else {
        final cachedData = impairmentsBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final local = cachedData.map((e) => ImpairmentModel.fromJson(e)).toList();
        final filtered = local
            .where((e) => e.assetId == assetId &&
                          e.organizationId == orgId &&
                          e.workspaceId == workspaceId)
            .toList();
        return Right(filtered);
      }
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getImpairments(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addImpairment(ImpairmentEntity impairment) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      if (impairment.organizationId != orgId || impairment.workspaceId != workspaceId) {
        return const Left(ServerFailure('Permission denied: Organization/workspace details do not match credentials'));
      }

      final model = ImpairmentModel.fromEntity(impairment);
      await impairmentsBox.put(model.id, model.toJson());

      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'impairments',
        documentId: model.id,
        payload: model.toJson(),
      );

      // Auto-post audit log
      final now = DateTime.now();
      final user = firebaseAuth.currentUser;
      final auditLog = AuditLogModel(
        id: (now.millisecondsSinceEpoch + 3).toString(), // ensure unique key
        userId: user?.email ?? 'Accountant',
        action: 'IMPAIRMENT',
        timestamp: now.millisecondsSinceEpoch,
        details: 'Impairment loss recognized: carrying amount written down to recoverable amount ${impairment.recoverableAmount}. Loss: ${impairment.impairmentLoss}',
        entityId: impairment.assetId,
        entityType: 'Asset',
        organizationId: orgId,
        workspaceId: workspaceId,
      );

      await auditLogsBox.put(auditLog.id, auditLog.toJson());
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'audit_logs',
        documentId: auditLog.id,
        payload: auditLog.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<UsageLogEntity>>> getUsageLogs(String assetId) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final querySnapshot = await firestore
            .collection('usage_logs')
            .where('assetId', isEqualTo: assetId)
            .where('organizationId', isEqualTo: orgId)
            .where('workspaceId', isEqualTo: workspaceId)
            .get();

        final List<UsageLogModel> remote = [];
        for (var doc in querySnapshot.docs) {
          remote.add(UsageLogModel.fromJson(doc.data()));
        }

        for (var item in remote) {
          await usageLogsBox.put(item.id, item.toJson());
        }

        return Right(remote);
      } else {
        final cachedData = usageLogsBox.values
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        final local = cachedData.map((e) => UsageLogModel.fromJson(e)).toList();
        final filtered = local
            .where((e) => e.assetId == assetId &&
                          e.organizationId == orgId &&
                          e.workspaceId == workspaceId)
            .toList();
        return Right(filtered);
      }
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getUsageLogs(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addUsageLog(UsageLogEntity log) async {
    try {
      final scope = await _getUserScope();
      final orgId = scope['orgId']!;
      final workspaceId = scope['workspaceId']!;

      if (log.organizationId != orgId || log.workspaceId != workspaceId) {
        return const Left(ServerFailure('Permission denied: Organization/workspace details do not match credentials'));
      }

      final model = UsageLogModel.fromEntity(log);
      await usageLogsBox.put(model.id, model.toJson());

      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'usage_logs',
        documentId: model.id,
        payload: model.toJson(),
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
