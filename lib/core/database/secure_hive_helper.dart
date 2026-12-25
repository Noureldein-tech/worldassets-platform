import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive/hive.dart';
import 'package:flutter/foundation.dart';

class SecureHiveHelper {
  static const _storage = FlutterSecureStorage();
  static const _keyName = 'hive_encryption_key';

  static Future<HiveAesCipher?> getEncryptionCipher() async {
    try {
      String? keyString;
      try {
        keyString = await _storage.read(key: _keyName);
      } catch (e) {
        debugPrint('Secure Storage read failed: $e');
      }

      List<int> encryptionKey;
      if (keyString == null) {
        encryptionKey = Hive.generateSecureKey();
        try {
          await _storage.write(key: _keyName, value: base64Url.encode(encryptionKey));
        } catch (e) {
          debugPrint('Secure Storage write failed: $e');
        }
      } else {
        encryptionKey = base64Url.decode(keyString);
      }
      return HiveAesCipher(encryptionKey);
    } catch (e) {
      debugPrint('Error generating or retrieving Hive encryption cipher: $e');
      // Fallback key of 32 bytes to ensure local caching does not crash
      final fallbackKey = List<int>.generate(32, (i) => (i * 7 + 13) % 256);
      return HiveAesCipher(fallbackKey);
    }
  }
}
