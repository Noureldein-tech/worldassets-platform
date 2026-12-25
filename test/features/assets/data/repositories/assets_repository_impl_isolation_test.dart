// ignore_for_file: subtype_of_sealed_class

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hive/hive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'package:assets_management/features/assets/data/repositories/assets_repository_impl.dart';
import 'package:assets_management/features/assets/data/models/asset_model.dart';
import 'package:assets_management/features/assets/domain/entities/asset_entity.dart';
import 'package:assets_management/features/assets/data/models/maintenance_model.dart';
import 'package:assets_management/core/services/sync/sync_manager.dart';

class MockFirebaseFirestore extends Mock implements FirebaseFirestore {}
class MockFirebaseAuth extends Mock implements FirebaseAuth {}
class MockUser extends Mock implements User {}
class MockBox extends Mock implements Box {}
class MockSyncManager extends Mock implements SyncManager {}
class MockConnectivity extends Mock implements Connectivity {}
class MockCollectionReference extends Mock implements CollectionReference<Map<String, dynamic>> {}
class MockDocumentReference extends Mock implements DocumentReference<Map<String, dynamic>> {}
class MockDocumentSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}
class MockQuery extends Mock implements Query<Map<String, dynamic>> {}
class MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}
class MockQueryDocumentSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}

void main() {
  late AssetsRepositoryImpl repository;
  late MockFirebaseFirestore mockFirestore;
  late MockFirebaseAuth mockAuth;
  late MockUser mockUser;
  late MockBox mockAssetsBox;
  late MockBox mockMaintenanceBox;
  late MockBox mockAuditLogsBox;
  late MockBox mockChangeEstimatesBox;
  late MockBox mockImpairmentsBox;
  late MockBox mockUsageLogsBox;
  late MockSyncManager mockSyncManager;
  late MockConnectivity mockConnectivity;

  late MockCollectionReference mockUsersCollection;
  late MockCollectionReference mockAssetsCollection;
  late MockCollectionReference mockMaintenanceCollection;
  
  late MockDocumentReference mockUserDocRef;
  late MockDocumentSnapshot mockUserDocSnapshot;

  late Box settingsBox;
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync();
    Hive.init(tempDir.path);
    settingsBox = await Hive.openBox('settings_box');
    await settingsBox.put('current_user_orgId', 'my_org');
    await settingsBox.put('current_user_workspaceId', 'my_workspace');

    mockFirestore = MockFirebaseFirestore();
    mockAuth = MockFirebaseAuth();
    mockUser = MockUser();
    mockAssetsBox = MockBox();
    mockMaintenanceBox = MockBox();
    mockAuditLogsBox = MockBox();
    mockChangeEstimatesBox = MockBox();
    mockImpairmentsBox = MockBox();
    mockUsageLogsBox = MockBox();
    mockSyncManager = MockSyncManager();
    mockConnectivity = MockConnectivity();

    mockUsersCollection = MockCollectionReference();
    mockAssetsCollection = MockCollectionReference();
    mockMaintenanceCollection = MockCollectionReference();
    mockUserDocRef = MockDocumentReference();
    mockUserDocSnapshot = MockDocumentSnapshot();

    repository = AssetsRepositoryImpl(
      firestore: mockFirestore,
      firebaseAuth: mockAuth,
      assetsBox: mockAssetsBox,
      maintenanceBox: mockMaintenanceBox,
      auditLogsBox: mockAuditLogsBox,
      changeEstimatesBox: mockChangeEstimatesBox,
      impairmentsBox: mockImpairmentsBox,
      usageLogsBox: mockUsageLogsBox,
      syncManager: mockSyncManager,
      connectivity: mockConnectivity,
    );

    // Default Auth / Firestore user setup
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.uid).thenReturn('user123');

    when(() => mockFirestore.collection('users')).thenReturn(mockUsersCollection);
    when(() => mockUsersCollection.doc('user123')).thenReturn(mockUserDocRef);
    when(() => mockUserDocRef.get()).thenAnswer((_) async => mockUserDocSnapshot);
    when(() => mockUserDocSnapshot.exists).thenReturn(true);
    when(() => mockUserDocSnapshot.data()).thenReturn({
      'orgId': 'my_org',
      'workspaceIds': ['my_workspace'],
    });
  });

  tearDown(() async {
    await settingsBox.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Data Isolation - getAssets()', () {
    test('online getAssets scopes Firestore query by organizationId and workspaceId', () async {
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);

      final mockQuery1 = MockQuery();
      final mockQuery2 = MockQuery();
      final mockQuerySnapshot = MockQuerySnapshot();

      when(() => mockFirestore.collection('assets')).thenReturn(mockAssetsCollection);
      when(() => mockAssetsCollection.where('organizationId', isEqualTo: 'my_org')).thenReturn(mockQuery1);
      when(() => mockQuery1.where('workspaceId', isEqualTo: 'my_workspace')).thenReturn(mockQuery2);
      when(() => mockQuery2.get()).thenAnswer((_) async => mockQuerySnapshot);
      when(() => mockQuerySnapshot.docs).thenReturn([]);
      when(() => mockAssetsBox.clear()).thenAnswer((_) async => 0);

      final result = await repository.getAssets();

      expect(result.isRight(), true);
      verify(() => mockAssetsCollection.where('organizationId', isEqualTo: 'my_org')).called(1);
      verify(() => mockQuery1.where('workspaceId', isEqualTo: 'my_workspace')).called(1);
    });

    test('offline getAssets filters Hive cache by organizationId and workspaceId', () async {
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);

      final asset1 = const AssetModel(
        id: '1',
        assetCode: 'AST-00001',
        name: 'My Asset',
        category: 'Machinery',
        categoryId: 'machinery',
        cost: 10000.0,
        salvageValue: 1000.0,
        acquiredAt: '01/01/2026',
        inServiceDate: '01/01/2026',
        usefulLifeYears: 5,
        depreciationMethod: 'Straight-line',
        status: 'Active',
        organizationId: 'my_org',
        workspaceId: 'my_workspace',
      );

      final assetOtherOrg = const AssetModel(
        id: '2',
        assetCode: 'AST-00002',
        name: 'Leaked Asset',
        category: 'Vehicles',
        categoryId: 'vehicles',
        cost: 20000.0,
        salvageValue: 2000.0,
        acquiredAt: '01/01/2026',
        inServiceDate: '01/01/2026',
        usefulLifeYears: 5,
        depreciationMethod: 'Straight-line',
        status: 'Active',
        organizationId: 'other_org',
        workspaceId: 'other_workspace',
      );

      when(() => mockAssetsBox.values).thenReturn([
        asset1.toJson(),
        assetOtherOrg.toJson(),
      ]);

      final result = await repository.getAssets();

      expect(result.isRight(), true);
      final list = result.getOrElse(() => []);
      expect(list.length, 1);
      expect(list.first.id, '1');
      expect(list.first.organizationId, 'my_org');
    });
  });

  group('Data Isolation - addAsset()', () {
    test('addAsset blocks writing assets of a different organization', () async {
      final mismatchedAsset = const AssetEntity(
        id: '3',
        assetCode: 'AST-00003',
        name: 'Mismatched Asset',
        category: 'Furniture',
        categoryId: 'furniture',
        cost: 5000.0,
        salvageValue: 500.0,
        acquiredAt: '01/01/2026',
        inServiceDate: '01/01/2026',
        usefulLifeYears: 5,
        depreciationMethod: 'Straight-line',
        status: 'Active',
        organizationId: 'different_org',
        workspaceId: 'my_workspace',
      );

      final result = await repository.addAsset(mismatchedAsset);

      expect(result.isLeft(), true);
      result.fold(
        (failure) => expect(failure.message, contains('Permission denied')),
        (_) => fail('Should have failed'),
      );
      verifyNever(() => mockAssetsBox.put(any(), any()));
    });
  });

  group('Data Isolation - getMaintenanceRecords()', () {
    test('online getMaintenanceRecords scopes Firestore query by organizationId and workspaceId', () async {
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);

      final mockQuery1 = MockQuery();
      final mockQuery2 = MockQuery();
      final mockQuery3 = MockQuery();
      final mockQuerySnapshot = MockQuerySnapshot();

      when(() => mockFirestore.collection('maintenance')).thenReturn(mockMaintenanceCollection);
      when(() => mockMaintenanceCollection.where('assetCode', isEqualTo: 'AST-00001')).thenReturn(mockQuery1);
      when(() => mockQuery1.where('organizationId', isEqualTo: 'my_org')).thenReturn(mockQuery2);
      when(() => mockQuery2.where('workspaceId', isEqualTo: 'my_workspace')).thenReturn(mockQuery3);
      when(() => mockQuery3.get()).thenAnswer((_) async => mockQuerySnapshot);
      when(() => mockQuerySnapshot.docs).thenReturn([]);

      final result = await repository.getMaintenanceRecords('AST-00001');

      expect(result.isRight(), true);
      verify(() => mockMaintenanceCollection.where('assetCode', isEqualTo: 'AST-00001')).called(1);
      verify(() => mockQuery1.where('organizationId', isEqualTo: 'my_org')).called(1);
      verify(() => mockQuery2.where('workspaceId', isEqualTo: 'my_workspace')).called(1);
    });

    test('offline getMaintenanceRecords filters Hive cache by organizationId and workspaceId', () async {
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.none]);

      final log1 = const MaintenanceModel(
        id: 'm1',
        assetCode: 'AST-00001',
        maintenanceDate: '01/01/2026',
        technicianId: 'tech1',
        cost: 200.0,
        details: 'Fixed widget',
        organizationId: 'my_org',
        workspaceId: 'my_workspace',
      );

      final logLeaked = const MaintenanceModel(
        id: 'm2',
        assetCode: 'AST-00001',
        maintenanceDate: '01/01/2026',
        technicianId: 'tech2',
        cost: 300.0,
        details: 'Leaked maintenance',
        organizationId: 'other_org',
        workspaceId: 'other_workspace',
      );

      when(() => mockMaintenanceBox.values).thenReturn([
        log1.toJson(),
        logLeaked.toJson(),
      ]);

      final result = await repository.getMaintenanceRecords('AST-00001');

      expect(result.isRight(), true);
      final list = result.getOrElse(() => []);
      expect(list.length, 1);
      expect(list.first.id, 'm1');
      expect(list.first.organizationId, 'my_org');
    });
  });
}
