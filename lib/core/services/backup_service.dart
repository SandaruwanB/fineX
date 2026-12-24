import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/accounts/accounts_provider.dart';
import '../../features/categories/categories_provider.dart';
import '../../features/scheduled_payments/scheduled_payments_provider.dart';
import '../../features/transactions/transactions_provider.dart';
import 'db_helper.dart';

/// Authenticated passphrase encryption for fineX backup archives.
///
/// Format (JSON envelope stored as `data.enc` inside `finex_backup.zip`):
/// - `v`: format version (`1`)
/// - `iter`: PBKDF2-HMAC-SHA256 iteration count (`60000`)
/// - `salt`: 16-byte random salt (base64)
/// - `nonce`: 16-byte random nonce (base64)
/// - `ct`: ciphertext produced with HMAC-SHA256 counter-mode keystream (base64)
/// - `mac`: Encrypt-then-MAC HMAC-SHA256 over version || salt || nonce || ct (base64)
class BackupCrypto {
  static const int _version = 1;
  static const int _iterations = 60000;
  static const int _saltLength = 16;
  static const int _nonceLength = 16;

  static String encryptJson(Map<String, dynamic> data, String passphrase) {
    final plaintext = utf8.encode(jsonEncode(data));
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltLength, (_) => rng.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(_nonceLength, (_) => rng.nextInt(256)),
    );

    final keyMaterial = _pbkdf2HmacSha256(
      utf8.encode(passphrase),
      salt,
      _iterations,
      64,
    );
    final encKey = keyMaterial.sublist(0, 32);
    final macKey = keyMaterial.sublist(32, 64);

    final ciphertext = _xorKeystream(
      Uint8List.fromList(plaintext),
      encKey,
      nonce,
    );
    final mac = _computeMac(macKey, _version, salt, nonce, ciphertext);

    return jsonEncode({
      'v': _version,
      'iter': _iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ct': base64Encode(ciphertext),
      'mac': base64Encode(mac),
    });
  }

  static Map<String, dynamic> decryptJson(
    String envelopeJson,
    String passphrase,
  ) {
    final decoded = jsonDecode(envelopeJson);
    if (decoded is! Map<String, dynamic> || decoded['v'] != _version) {
      throw const FormatException('Unsupported encrypted backup format.');
    }

    final iterations = (decoded['iter'] as num?)?.toInt() ?? _iterations;
    final salt = base64Decode(decoded['salt'] as String);
    final nonce = base64Decode(decoded['nonce'] as String);
    final ciphertext = base64Decode(decoded['ct'] as String);
    final expectedMac = base64Decode(decoded['mac'] as String);

    final keyMaterial = _pbkdf2HmacSha256(
      utf8.encode(passphrase),
      salt,
      iterations,
      64,
    );
    final encKey = keyMaterial.sublist(0, 32);
    final macKey = keyMaterial.sublist(32, 64);

    final actualMac = _computeMac(macKey, _version, salt, nonce, ciphertext);
    if (!_constantTimeEquals(actualMac, expectedMac)) {
      throw const BackupDecryptionException(
        'Incorrect backup passphrase or corrupted archive.',
      );
    }

    final plaintext = _xorKeystream(ciphertext, encKey, nonce);
    final parsed = jsonDecode(utf8.decode(plaintext));
    if (parsed is! Map<String, dynamic>) {
      throw const FormatException('Invalid decrypted backup payload.');
    }
    return parsed;
  }

  static Uint8List _pbkdf2HmacSha256(
    List<int> password,
    List<int> salt,
    int iterations,
    int keyLength,
  ) {
    const hashLen = 32;
    final blockCount = (keyLength + hashLen - 1) ~/ hashLen;
    final out = Uint8List(blockCount * hashLen);
    final hmac = Hmac(sha256, password);

    for (int block = 1; block <= blockCount; block++) {
      final saltBlock = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt);
      saltBlock[salt.length] = (block >> 24) & 0xFF;
      saltBlock[salt.length + 1] = (block >> 16) & 0xFF;
      saltBlock[salt.length + 2] = (block >> 8) & 0xFF;
      saltBlock[salt.length + 3] = block & 0xFF;

      var u = hmac.convert(saltBlock).bytes;
      final t = Uint8List.fromList(u);

      for (int i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }

      out.setRange((block - 1) * hashLen, block * hashLen, t);
    }
    return Uint8List.sublistView(out, 0, keyLength);
  }

  static Uint8List _xorKeystream(
    Uint8List input,
    Uint8List encKey,
    Uint8List nonce,
  ) {
    final output = Uint8List(input.length);
    final hmac = Hmac(sha256, encKey);
    final counterInput = Uint8List(nonce.length + 4)
      ..setRange(0, nonce.length, nonce);

    int offset = 0;
    int counter = 0;
    while (offset < input.length) {
      counterInput[nonce.length] = (counter >> 24) & 0xFF;
      counterInput[nonce.length + 1] = (counter >> 16) & 0xFF;
      counterInput[nonce.length + 2] = (counter >> 8) & 0xFF;
      counterInput[nonce.length + 3] = counter & 0xFF;

      final block = hmac.convert(counterInput).bytes;
      final remaining = input.length - offset;
      final chunk = remaining < block.length ? remaining : block.length;
      for (int i = 0; i < chunk; i++) {
        output[offset + i] = input[offset + i] ^ block[i];
      }
      offset += chunk;
      counter++;
    }
    return output;
  }

  static Uint8List _computeMac(
    Uint8List macKey,
    int version,
    Uint8List salt,
    Uint8List nonce,
    Uint8List ciphertext,
  ) {
    final data = BytesBuilder(copy: false)
      ..addByte(version)
      ..add(salt)
      ..add(nonce)
      ..add(ciphertext);
    return Uint8List.fromList(Hmac(sha256, macKey).convert(data.toBytes()).bytes);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

class BackupDecryptionException implements Exception {
  final String message;
  const BackupDecryptionException(this.message);

  @override
  String toString() => message;
}

class BackupService {
  static const String encryptedEntryName = 'data.enc';
  static const String legacyPlainEntryName = 'data.json';

  static Future<bool> exportBackup(
    BuildContext context, {
    required String passphrase,
  }) async {
    final box = context.findRenderObject() as RenderBox?;
    try {
      final data = await DbHelper.exportAllData();
      final encryptedEnvelope = BackupCrypto.encryptJson(data, passphrase);
      final encryptedBytes = utf8.encode(encryptedEnvelope);

      final archive = Archive();
      archive.addFile(
        ArchiveFile(encryptedEntryName, encryptedBytes.length, encryptedBytes),
      );

      final zipBytes = ZipEncoder().encode(archive);
      if (zipBytes == null) return false;

      if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
        final savePath = await FilePicker.platform.saveFile(
          dialogTitle: 'Save Encrypted fineX Backup',
          fileName: 'finex_backup.zip',
          type: FileType.custom,
          allowedExtensions: ['zip'],
        );
        if (savePath == null || savePath.isEmpty) return false;
        final normalizedPath =
            savePath.toLowerCase().endsWith('.zip') ? savePath : '$savePath.zip';
        await File(normalizedPath).writeAsBytes(zipBytes);
        return true;
      }

      final tempDir = await getTemporaryDirectory();
      final backupFile = File('${tempDir.path}/finex_backup.zip');
      await backupFile.writeAsBytes(zipBytes);

      final shareResult = await Share.shareXFiles(
        [XFile(backupFile.path, mimeType: 'application/zip')],
        subject: 'fineX Encrypted Backup',
        sharePositionOrigin:
            box != null ? box.localToGlobal(Offset.zero) & box.size : null,
      );

      return shareResult.status == ShareResultStatus.success;
    } catch (e) {
      debugPrint('Backup export failed: $e');
      return false;
    }
  }

  static Future<bool> importBackup(
    BuildContext context,
    WidgetRef ref, {
    required Future<String?> Function() requestPassphrase,
  }) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );

      if (result == null || result.files.single.path == null) {
        return false;
      }

      final file = File(result.files.single.path!);
      final bytes = await file.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);

      final Map<String, dynamic> dataMap;
      final encryptedFile = archive.findFile(encryptedEntryName);
      if (encryptedFile != null) {
        final passphrase = await requestPassphrase();
        if (passphrase == null || passphrase.isEmpty) {
          return false;
        }
        final envelopeString = utf8.decode(encryptedFile.content as List<int>);
        dataMap = BackupCrypto.decryptJson(envelopeString, passphrase);
      } else {
        // Backwards compatibility with legacy unencrypted data.json backups
        final legacyFile = archive.findFile(legacyPlainEntryName);
        if (legacyFile == null) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Invalid backup file: archive data not found.'),
              ),
            );
          }
          return false;
        }
        final contentString = utf8.decode(legacyFile.content as List<int>);
        dataMap = jsonDecode(contentString) as Map<String, dynamic>;
      }

      await DbHelper.restoreAllData(dataMap);

      await ref.read(accountsProvider.notifier).loadAccounts();
      await ref.read(categoriesProvider.notifier).loadCategories();
      await ref.read(transactionsProvider.notifier).loadTransactions();
      await ref.read(scheduledPaymentsProvider.notifier).loadAll();

      return true;
    } on BackupDecryptionException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
      return false;
    } catch (e) {
      debugPrint('Backup import failed: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error restoring backup: $e')),
        );
      }
      return false;
    }
  }
}
