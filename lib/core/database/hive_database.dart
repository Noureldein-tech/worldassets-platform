import 'package:hive_flutter/hive_flutter.dart';
import 'models/sync_mutation_model.dart';
import 'secure_hive_helper.dart';

class HiveDatabase {
  static Future<void> init() async {
    await Hive.initFlutter();

    // Register Adapters
    Hive.registerAdapter(SyncMutationAdapter());

    // Get secure encryption cipher
    final cipher = await SecureHiveHelper.getEncryptionCipher();

    // Open Boxes
    await Future.wait([
      Hive.openBox<SyncMutation>('sync_queue_box', encryptionCipher: cipher),
      Hive.openBox('settings_box', encryptionCipher: cipher),
      Hive.openBox('assets_box', encryptionCipher: cipher),
      Hive.openBox('categories_box', encryptionCipher: cipher),
      Hive.openBox('locations_box', encryptionCipher: cipher),
      Hive.openBox('departments_box', encryptionCipher: cipher),
      Hive.openBox('cost_centers_box', encryptionCipher: cipher),
      Hive.openBox('maintenance_box', encryptionCipher: cipher),
      Hive.openBox('impairments_box', encryptionCipher: cipher),
      Hive.openBox('change_estimates_box', encryptionCipher: cipher),
      Hive.openBox('audit_logs_box', encryptionCipher: cipher),
      Hive.openBox('usage_logs_box', encryptionCipher: cipher),
      Hive.openBox('organization_counters', encryptionCipher: cipher),
      Hive.openBox('organization_profile_box', encryptionCipher: cipher),
      Hive.openBox('notifications_box', encryptionCipher: cipher),
      Hive.openBox('workspace_members_box', encryptionCipher: cipher),
    ]);
  }
}
