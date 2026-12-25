import 'dart:io';
import 'package:hive/hive.dart';
import 'package:assets_management/core/database/models/sync_mutation_model.dart';

void main() async {
  final scratchDir = 'C:\\Users\\Dell_G15\\.gemini\\antigravity-ide\\scratch';
  Hive.init(scratchDir);

  // Generate fallback key
  final fallbackKey = List<int>.generate(32, (i) => (i * 7 + 13) % 256);
  final cipher = HiveAesCipher(fallbackKey);

  print('--- Reading settings_box with fallback key ---');
  try {
    final settingsBox = await Hive.openBox('settings_box', encryptionCipher: cipher);
    if (settingsBox.isEmpty) {
      print('  (Settings box opened but is empty)');
    }
    for (var key in settingsBox.keys) {
      print('  $key: ${settingsBox.get(key)}');
    }
    await settingsBox.close();
  } catch (e) {
    print('Failed to open settings_box with fallback key: $e');
  }

  print('\n--- Reading sync_queue_box with fallback key ---');
  try {
    Hive.registerAdapter(SyncMutationAdapter());
    final syncBox = await Hive.openBox<SyncMutation>('sync_queue_box', encryptionCipher: cipher);
    if (syncBox.isEmpty) {
      print('  (Sync queue box opened but is empty)');
    }
    for (var key in syncBox.keys) {
      final val = syncBox.get(key);
      if (val != null) {
        print('  Key: $key');
        print('    Action: ${val.action}');
        print('    Collection: ${val.collection}');
        print('    DocumentId: ${val.documentId}');
        print('    Timestamp: ${val.timestamp}');
        print('    Payload: ${val.payload}');
      }
    }
    await syncBox.close();
  } catch (e) {
    print('Failed to open sync_queue_box with fallback key: $e');
  }
}
