import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive/hive.dart';

class SecureHiveHelper {
  static const _storage = FlutterSecureStorage();
  static const _keyName = 'hive_encryption_key';

  /// Retrieves or generates the 256-bit AES key stored in platform secure storage.
  ///
  /// Fails closed if secure storage cannot be read or written, rather than falling
  /// back to a static/predictable key or an unpersisted ephemeral key.
  static Future<HiveAesCipher> getEncryptionCipher() async {
    String? keyString;
    try {
      keyString = await _storage.read(key: _keyName);
    } catch (e) {
      throw StateError(
        'Failed to access secure storage for local Hive encryption key: $e',
      );
    }

    final List<int> encryptionKey;
    if (keyString == null) {
      encryptionKey = Hive.generateSecureKey();
      try {
        await _storage.write(
          key: _keyName,
          value: base64Url.encode(encryptionKey),
        );
      } catch (e) {
        throw StateError(
          'Failed to persist generated Hive encryption key to secure storage: $e',
        );
      }
    } else {
      try {
        encryptionKey = base64Url.decode(keyString);
      } catch (e) {
        throw StateError('Stored Hive encryption key is corrupted: $e');
      }
      if (encryptionKey.length != 32) {
        throw StateError(
          'Stored Hive encryption key must be 32 bytes (got ${encryptionKey.length}).',
        );
      }
    }

    return HiveAesCipher(encryptionKey);
  }
}
