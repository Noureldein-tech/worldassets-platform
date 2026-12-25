// ignore_for_file: subtype_of_sealed_class

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:assets_management/core/database/models/sync_mutation_model.dart';
import 'package:assets_management/core/services/sync/sync_manager.dart';

class MockFirebaseFirestore extends Mock implements FirebaseFirestore {}
class MockCollectionReference extends Mock implements CollectionReference<Map<String, dynamic>> {}
class MockDocumentReference extends Mock implements DocumentReference<Map<String, dynamic>> {}
class MockDocumentSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}
class MockConnectivity extends Mock implements Connectivity {}

void main() {
  late Directory tempDir;
  late Box<SyncMutation> outboxBox;
  late MockFirebaseFirestore mockFirestore;
  late MockCollectionReference mockCollection;
  late MockDocumentReference mockDocRef;
  late MockDocumentSnapshot mockSnapshot;
  late MockConnectivity mockConnectivity;
  late SyncManager syncManager;

  setUpAll(() {
    registerFallbackValue(SetOptions(merge: true));
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_sync_test');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(SyncMutationAdapter());
    }
    outboxBox = await Hive.openBox<SyncMutation>('sync_queue_box');

    mockFirestore = MockFirebaseFirestore();
    mockCollection = MockCollectionReference();
    mockDocRef = MockDocumentReference();
    mockSnapshot = MockDocumentSnapshot();
    mockConnectivity = MockConnectivity();

    when(() => mockFirestore.collection(any())).thenReturn(mockCollection);
    when(() => mockCollection.doc(any())).thenReturn(mockDocRef);
    when(() => mockDocRef.get()).thenAnswer((_) async => mockSnapshot);
    when(() => mockDocRef.set(any(), any())).thenAnswer((_) async => {});
    when(() => mockDocRef.delete()).thenAnswer((_) async => {});
    when(() => mockSnapshot.exists).thenReturn(false);

    when(() => mockConnectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
    when(() => mockConnectivity.onConnectivityChanged)
        .thenAnswer((_) => Stream.value([ConnectivityResult.wifi]));

    syncManager = SyncManager(
      firestore: mockFirestore,
      outboxBox: outboxBox,
      connectivity: mockConnectivity,
    );
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('queueMutation should add mutation to outbox', () async {
    when(() => mockConnectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);

    await syncManager.queueMutation(
      action: 'CREATE',
      collection: 'assets',
      documentId: 'asset123',
      payload: {'name': 'Asset 1'},
    );

    expect(outboxBox.length, 1);
    final mutation = outboxBox.values.first;
    expect(mutation.action, 'CREATE');
    expect(mutation.collection, 'assets');
    expect(mutation.documentId, 'asset123');
    expect(mutation.payload, {'name': 'Asset 1'});
  });

  test('syncOutbox upload CREATE mutation if remote does not exist', () async {
    when(() => mockConnectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);

    await syncManager.queueMutation(
      action: 'CREATE',
      collection: 'assets',
      documentId: 'asset123',
      payload: {'name': 'Asset 1'},
    );

    await syncManager.syncOutbox();

    verify(() => mockDocRef.set(
      any(that: isA<Map<String, dynamic>>().having((m) => m['name'], 'name', 'Asset 1')),
      any(),
    )).called(1);
    expect(outboxBox.isEmpty, true);
  });

  test('syncOutbox discards CREATE mutation if remote is newer (LWW conflict resolution)', () async {
    when(() => mockConnectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);

    await syncManager.queueMutation(
      action: 'CREATE',
      collection: 'assets',
      documentId: 'asset123',
      payload: {'name': 'Asset 1'},
    );

    when(() => mockSnapshot.exists).thenReturn(true);
    when(() => mockSnapshot.data()).thenReturn({
      'last_modified_timestamp': DateTime.now().millisecondsSinceEpoch + 100000,
    });

    await syncManager.syncOutbox();

    verifyNever(() => mockDocRef.set(any(), any()));
    expect(outboxBox.isEmpty, true); // discarded (true response)
  });

  test('syncOutbox executes DELETE mutation successfully', () async {
    when(() => mockConnectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);

    await syncManager.queueMutation(
      action: 'DELETE',
      collection: 'assets',
      documentId: 'asset123',
      payload: {},
    );

    await syncManager.syncOutbox();

    verify(() => mockDocRef.delete()).called(1);
    expect(outboxBox.isEmpty, true);
  });
}
