import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive/hive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../database/models/sync_mutation_model.dart';

class SyncManager {
  final FirebaseFirestore firestore;
  final Box<SyncMutation> outboxBox;
  final Connectivity _connectivity;
  StreamSubscription? _connectivitySubscription;
  bool _isSyncing = false;

  final _onSyncCompletedController = StreamController<void>.broadcast();
  Stream<void> get onSyncCompleted => _onSyncCompletedController.stream;

  SyncManager({
    required this.firestore,
    required this.outboxBox,
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  void startMonitoring() {
    if (_connectivitySubscription != null) return;
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((event) {
      final hasConnection = event.any((result) => result != ConnectivityResult.none);
      if (hasConnection) {
        syncOutbox();
      }
    });
  }

  void stopMonitoring() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }

  Future<void> queueMutation({
    required String action,
    required String collection,
    required String documentId,
    required Map<String, dynamic> payload,
  }) async {
    final mutation = SyncMutation.fromMap(
      DateTime.now().microsecondsSinceEpoch.toString(),
      action,
      collection,
      documentId,
      DateTime.now().millisecondsSinceEpoch,
      payload,
    );
    await outboxBox.add(mutation);
    
    // Attempt automatic sync if online
    final connectivity = await _connectivity.checkConnectivity();
    final hasConnection = connectivity.any((result) => result != ConnectivityResult.none);
    
    if (hasConnection) {
      await syncOutbox();
    }
  }

  Future<void> syncOutbox() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      while (outboxBox.isNotEmpty) {
        final key = outboxBox.keys.first;
        final mutation = outboxBox.get(key);
        if (mutation == null) {
          await outboxBox.delete(key);
          continue;
        }

        bool success = await _uploadToFirestore(mutation);
        if (success) {
          await outboxBox.delete(key);
        } else {
          // Stop queue execution on connection or write errors
          break;
        }
      }
    } catch (_) {
      // Capture structural logs/exceptions
    } finally {
      _isSyncing = false;
      _onSyncCompletedController.add(null);
    }
  }

  Future<bool> _uploadToFirestore(SyncMutation mutation) async {
    try {
      final docRef = firestore.collection(mutation.collection).doc(mutation.documentId);
      
      if (mutation.action == 'CREATE' || mutation.action == 'UPDATE') {
        // Enforce Last-Write-Wins (LWW) conflict resolution using timestamps
        final docSnap = await docRef.get();
        if (docSnap.exists) {
          final remoteData = docSnap.data();
          final remoteTimestamp = remoteData?['last_modified_timestamp'] as int?;
          if (remoteTimestamp != null && remoteTimestamp > mutation.timestamp) {
            // Remote is newer, discard client mutation safely
            return true;
          }
        }
        
        final Map<String, dynamic> writePayload = Map<String, dynamic>.from(mutation.payload);
        writePayload['last_modified_timestamp'] = mutation.timestamp;

        // Scoped counter and transaction-based asset code resolution for temporary codes
        if (mutation.collection == 'assets' && (writePayload['assetCode'] as String? ?? '').startsWith('TEMP-')) {
          final orgId = writePayload['organizationId'] as String? ?? 'default_org';
          final workspaceId = writePayload['workspaceId'] as String? ?? 'default_workspace';
          final previousAssetCode = writePayload['assetCode'] as String;

          final counterDocRef = firestore.collection('counters').doc('${orgId}_$workspaceId');
          
          final int newCount = await firestore.runTransaction<int>((transaction) async {
            final snapshot = await transaction.get(counterDocRef);
            if (!snapshot.exists) {
              transaction.set(counterDocRef, {'assetCounter': 1});
              return 1;
            } else {
              final data = snapshot.data();
              final currentCounter = (data?['assetCounter'] as num?)?.toInt() ?? 0;
              final updatedCounter = currentCounter + 1;
              transaction.update(counterDocRef, {'assetCounter': updatedCounter});
              return updatedCounter;
            }
          });
          
          final officialAssetCode = 'AST-${newCount.toString().padLeft(5, '0')}';
          writePayload['assetCode'] = officialAssetCode;

          // Create an Audit Log entry for the code resolution
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          final auditLogId = nowMs.toString();
          
          final auditLog = {
            'id': auditLogId,
            'userId': 'system',
            'action': 'ASSET_CODE_RESOLVED',
            'timestamp': nowMs,
            'details': 'Asset code resolved from $previousAssetCode to $officialAssetCode.',
            'entityId': mutation.documentId,
            'entityType': 'Asset',
            'oldValues': {'assetCode': previousAssetCode},
            'newValues': {'assetCode': officialAssetCode},
            'previousAssetCode': previousAssetCode,
            'newAssetCode': officialAssetCode,
            'organizationId': orgId,
            'workspaceId': workspaceId,
            'last_modified_timestamp': nowMs,
          };
          
          // Write audit log to Firestore
          await firestore.collection('audit_logs').doc(auditLogId).set(auditLog);
          
          // Update local audit logs Hive cache if open
          try {
            final auditLogsBox = Hive.box('audit_logs_box');
            if (auditLogsBox.isOpen) {
              await auditLogsBox.put(auditLogId, auditLog);
            }
          } catch (e) {
            // ignore
          }

          // Update local Hive cache of assets box immediately
          try {
            final assetsBox = Hive.box('assets_box');
            if (assetsBox.isOpen && assetsBox.containsKey(mutation.documentId)) {
              final cachedMap = Map<String, dynamic>.from(assetsBox.get(mutation.documentId) as Map);
              cachedMap['assetCode'] = officialAssetCode;
              await assetsBox.put(mutation.documentId, cachedMap);
            }
          } catch (e) {
            // ignore
          }
        }
        
        await docRef.set(writePayload, SetOptions(merge: true));
      } else if (mutation.action == 'DELETE') {
        await docRef.delete();
      }
      return true;
    } catch (e) {
      return false;
    }
  }
}
