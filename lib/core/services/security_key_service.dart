import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecurityKeyService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    mOptions: MacOsOptions(useDataProtectionKeyChain: false),
  );

  static const String _dbKeyStorageName = 'finex_db_aes_key_v1';
  static String? _cachedKey;

  static Future<String> getDatabaseEncryptionKey() async {
    if (_cachedKey != null) {
      return _cachedKey!;
    }

    Object? lastError;
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        String? key = await _storage.read(key: _dbKeyStorageName);
        if (key == null || key.isEmpty) {
          final random = Random.secure();
          final bytes = List<int>.generate(32, (_) => random.nextInt(256));
          key = base64UrlEncode(bytes);

          await _storage.write(key: _dbKeyStorageName, value: key);
        }
        _cachedKey = key;
        return key;
      } catch (e) {
        lastError = e;
        if (attempt == 0) {
          await Future.delayed(const Duration(milliseconds: 150));
        }
      }
    }

    throw StateError(
      'Unable to access hardware-backed secure storage for database key: $lastError',
    );
  }

  static bool get isEncryptionActive => true;
}
