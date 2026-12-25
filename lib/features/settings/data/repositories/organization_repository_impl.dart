import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/services/sync/sync_manager.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/data/models/user_model.dart';
import '../../domain/entities/organization_entity.dart';
import '../../domain/repositories/organization_repository.dart';
import '../models/organization_model.dart';

class OrganizationRepositoryImpl implements OrganizationRepository {
  final FirebaseFirestore firestore;
  final Box organizationProfileBox;
  final Box workspaceMembersBox;
  final SyncManager syncManager;
  final Connectivity connectivity;

  OrganizationRepositoryImpl({
    required this.firestore,
    required this.organizationProfileBox,
    required this.workspaceMembersBox,
    required this.syncManager,
    Connectivity? connectivity,
  }) : connectivity = connectivity ?? Connectivity();

  @override
  Future<Either<Failure, OrganizationEntity>> getOrganization(String orgId) async {
    final defaultOrg = OrganizationEntity(
      id: orgId,
      name: '',
      industry: '',
      location: '',
      email: '',
      phone: '',
      logoUrl: '',
      valuation: 0.0,
      employeeCount: 0,
      capitalizationThreshold: 0.0,
      currency: 'EGP',
    );
    try {
      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = !connectivityResult.contains(ConnectivityResult.none);

      if (isOnline) {
        final doc = await firestore.collection('organizations').doc(orgId).get().timeout(const Duration(seconds: 4));
        if (doc.exists && doc.data() != null) {
          final model = OrganizationModel.fromJson(doc.data()!);
          await _cacheOrganization(model);
          return Right(model);
        }
      }

      // Offline fallback
      final cachedMap = organizationProfileBox.get(orgId) as Map?;
      if (cachedMap != null) {
        final model = OrganizationModel.fromJson(Map<String, dynamic>.from(cachedMap));
        // Ensure settings box is in sync with active organization values
        final settingsBox = Hive.box('settings_box');
        await settingsBox.put('capitalization_threshold', model.capitalizationThreshold);
        await settingsBox.put('currency', model.currency);
        return Right(model);
      }

      return Right(defaultOrg);
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getOrganization(): $e');
        return Right(defaultOrg);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveOrganization(OrganizationEntity org) async {
    try {
      final model = OrganizationModel.fromEntity(org);
      final json = model.toJson();

      // Save locally
      await organizationProfileBox.put(org.id, json);

      // Keep settings_box in sync
      final settingsBox = Hive.box('settings_box');
      await settingsBox.put('capitalization_threshold', org.capitalizationThreshold);
      await settingsBox.put('currency', org.currency);

      // Queue for Firestore sync
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'organizations',
        documentId: org.id,
        payload: json,
      );

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<UserEntity>>> getWorkspaceMembers(String orgId) async {
    try {
      final connectivityResult = await connectivity.checkConnectivity();
      final isOnline = !connectivityResult.contains(ConnectivityResult.none);

      if (isOnline) {
        // Query users in organization
        final userQuery = await firestore
            .collection('users')
            .where('orgId', isEqualTo: orgId)
            .get()
            .timeout(const Duration(seconds: 4));

        final List<UserModel> members = userQuery.docs
            .map((doc) => UserModel.fromJson(doc.data()))
            .toList();

        // Also query pending invitations to show them
        final inviteQuery = await firestore
            .collection('invitations')
            .where('orgId', isEqualTo: orgId)
            .where('status', isEqualTo: 'pending')
            .get()
            .timeout(const Duration(seconds: 4));

        final List<UserModel> invitedMembers = inviteQuery.docs.map((doc) {
          final data = doc.data();
          return UserModel(
            id: doc.id,
            email: data['email'] as String? ?? '',
            firstName: data['firstName'] as String? ?? 'Invited',
            lastName: data['lastName'] as String? ?? 'User',
            jobTitle: data['jobTitle'] as String? ?? 'Pending',
            phone: '',
            role: data['role'] as String? ?? 'Technician',
            profileComplete: false,
          );
        }).toList();

        final allMembers = [...members, ...invitedMembers];

        // Cache locally
        final jsonList = allMembers.map((m) => m.toJson()).toList();
        await workspaceMembersBox.put('members_$orgId', jsonEncode(jsonList));

        // Update the employeeCount in local organization profile cache as well
        final cachedOrgMap = organizationProfileBox.get(orgId) as Map?;
        if (cachedOrgMap != null) {
          final updatedMap = Map<String, dynamic>.from(cachedOrgMap);
          updatedMap['employeeCount'] = allMembers.length;
          await organizationProfileBox.put(orgId, updatedMap);
        }

        return Right(allMembers);
      }

      // Offline fallback
      final cachedStr = workspaceMembersBox.get('members_$orgId') as String?;
      if (cachedStr != null) {
        final jsonList = jsonDecode(cachedStr) as List;
        final members = jsonList
            .map((item) => UserModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        return Right(members);
      }

      return const Right([]);
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        debugPrint('Firestore permission-denied in getWorkspaceMembers(): $e');
        return const Right([]);
      }
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> inviteUser({
    required String email,
    required String firstName,
    required String lastName,
    required String jobTitle,
    required String role,
    required String orgId,
    required List<String> workspaceIds,
  }) async {
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final invitationId = 'invite_$email';

      final inviteMap = {
        'id': invitationId,
        'email': email,
        'firstName': firstName,
        'lastName': lastName,
        'jobTitle': jobTitle,
        'role': role,
        'orgId': orgId,
        'workspaceIds': workspaceIds,
        'status': 'pending',
        'createdAt': nowMs,
      };

      // Queue invitation creation
      await syncManager.queueMutation(
        action: 'CREATE',
        collection: 'invitations',
        documentId: invitationId,
        payload: inviteMap,
      );

      // Optimistically update local workspace members box
      final cachedStr = workspaceMembersBox.get('members_$orgId') as String?;
      List<dynamic> currentList = [];
      if (cachedStr != null) {
        currentList = jsonDecode(cachedStr) as List;
      }
      final optimisticUser = UserModel(
        id: invitationId,
        email: email,
        firstName: firstName,
        lastName: lastName,
        jobTitle: jobTitle,
        phone: '',
        role: role,
        profileComplete: false,
      );
      currentList.add(optimisticUser.toJson());
      await workspaceMembersBox.put('members_$orgId', jsonEncode(currentList));

      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  Future<void> _cacheOrganization(OrganizationModel model) async {
    await organizationProfileBox.put(model.id, model.toJson());
    // Keep settings_box in sync
    final settingsBox = Hive.box('settings_box');
    await settingsBox.put('capitalization_threshold', model.capitalizationThreshold);
    await settingsBox.put('currency', model.currency);
  }
}
