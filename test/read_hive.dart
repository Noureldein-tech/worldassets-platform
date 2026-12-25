import 'dart:io';
import 'package:hive/hive.dart';
import 'package:assets_management/core/database/models/sync_mutation_model.dart';

void main() async {
  final scratchDir = 'C:\\Users\\Dell_G15\\.gemini\\antigravity-ide\\scratch';

  Hive.init(scratchDir);

  print('\n--- Reading settings_box ---');
  try {
    final settingsBox = await Hive.openBox('settings_box');
    if (settingsBox.isEmpty) {
      print('  (Settings box is empty)');
    }
    for (var key in settingsBox.keys) {
      print('  $key: ${settingsBox.get(key)}');
    }
    await settingsBox.close();
  } catch (e) {
    print('Error reading settings_box: $e');
  }

  print('\n--- Reading sync_queue_box ---');
  try {
    Hive.registerAdapter(SyncMutationAdapter());
    final syncBox = await Hive.openBox<SyncMutation>('sync_queue_box');
    if (syncBox.isEmpty) {
      print('  (Sync queue box is empty)');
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
    print('Error reading sync_queue_box: $e');
  }
}
