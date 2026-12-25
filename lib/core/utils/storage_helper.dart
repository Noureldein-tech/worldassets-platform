import 'dart:io';
import 'package:path_provider/path_provider.dart';

class StorageHelper {
  /// Resolves the 'WorldAssets' directory with fallback logic.
  /// Preferred: Documents/WorldAssets/ or Downloads/WorldAssets/
  /// Fallback: getExternalStorageDirectory() or getApplicationDocumentsDirectory() + /WorldAssets
  static Future<Directory> getWorldAssetsDirectory() async {
    try {
      if (Platform.isWindows) {
        final home = Platform.environment['USERPROFILE'];
        if (home != null) {
          // Attempt Documents
          final docsDir = Directory('$home\\Documents\\WorldAssets');
          if (!await docsDir.exists()) {
            await docsDir.create(recursive: true);
          }
          return docsDir;
        }
      } else if (Platform.isAndroid) {
        // Attempt public Downloads
        final downloadsPath = '/storage/emulated/0/Download/WorldAssets';
        final downloadsDir = Directory(downloadsPath);
        if (!await downloadsDir.exists()) {
          await downloadsDir.create(recursive: true);
        }
        // Test write permission
        final testFile = File('${downloadsDir.path}/.write_test');
        await testFile.writeAsString('test');
        await testFile.delete();
        return downloadsDir;
      }
    } catch (e) {
      // Catch permission errors or file system exceptions and fallback
      // to app sandbox folders to prevent crashes.
    }

    Directory? baseDir;
    try {
      if (Platform.isAndroid) {
        baseDir = await getExternalStorageDirectory();
      }
    } catch (_) {}

    baseDir ??= await getApplicationDocumentsDirectory();
    final fallbackDir = Directory('${baseDir.path}/WorldAssets');
    if (!await fallbackDir.exists()) {
      await fallbackDir.create(recursive: true);
    }
    return fallbackDir;
  }
}
