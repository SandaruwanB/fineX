import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:finex/core/services/backup_service.dart';

void main() {
  group('BackupCrypto Authenticated Encryption Tests', () {
    final sampleVault = <String, dynamic>{
      'accounts': [
        {'id': 'acc_1', 'name': 'Cash', 'balance': 12500.50, 'type': 'cash'},
      ],
      'transactions': [
        {
          'id': 'tx_1',
          'flow_direction': 'OUTFLOW',
          'amount': 450.0,
          'description': 'Coffee',
        },
      ],
    };

    test('encryptJson and decryptJson roundtrip preserves exact payload', () {
      const passphrase = 'correct-horse-battery';
      final envelope = BackupCrypto.encryptJson(sampleVault, passphrase);

      expect(envelope.contains('Coffee'), isFalse);
      expect(envelope.contains('12500.5'), isFalse);

      final decrypted = BackupCrypto.decryptJson(envelope, passphrase);
      expect(decrypted, equals(sampleVault));
    });

    test('decryptJson rejects wrong passphrase with BackupDecryptionException', () {
      final envelope = BackupCrypto.encryptJson(sampleVault, 'secret-pass-1');

      expect(
        () => BackupCrypto.decryptJson(envelope, 'wrong-pass-2'),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test('decryptJson rejects tampered ciphertext via Encrypt-then-MAC', () {
      const passphrase = 'vault-passphrase';
      final envelope = BackupCrypto.encryptJson(sampleVault, passphrase);
      final map = jsonDecode(envelope) as Map<String, dynamic>;

      final ctBytes = base64Decode(map['ct'] as String);
      ctBytes[0] = ctBytes[0] ^ 0xFF;
      map['ct'] = base64Encode(ctBytes);

      expect(
        () => BackupCrypto.decryptJson(jsonEncode(map), passphrase),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test('same plaintext encrypted twice uses fresh salt and nonce', () {
      const passphrase = 'same-passphrase';
      final env1 = BackupCrypto.encryptJson(sampleVault, passphrase);
      final env2 = BackupCrypto.encryptJson(sampleVault, passphrase);

      expect(env1, isNot(equals(env2)));
      expect(BackupCrypto.decryptJson(env1, passphrase), equals(sampleVault));
      expect(BackupCrypto.decryptJson(env2, passphrase), equals(sampleVault));
    });
  });
}
