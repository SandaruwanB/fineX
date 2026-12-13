import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finex/features/accounts/accounts_provider.dart';

void main() {
  group('Account Model & Default / System Status Tests', () {
    test('Account serialization and deserialization with isDefault and isSystem flags', () {
      final account = Account(
        id: 'acc_001',
        name: 'Primary Vault',
        balance: 25000.50,
        type: 'savings',
        color: const Color(0xFF3B82F6),
        isDefault: true,
        isSystem: true,
      );

      final map = account.toMap();
      expect(map['id'], 'acc_001');
      expect(map['name'], 'Primary Vault');
      expect(map['balance'], 25000.50);
      expect(map['type'], 'savings');
      expect(map['is_default'], 1);
      expect(map['is_system'], 1);

      final roundtrip = Account.fromMap(map);
      expect(roundtrip.id, 'acc_001');
      expect(roundtrip.name, 'Primary Vault');
      expect(roundtrip.balance, 25000.50);
      expect(roundtrip.type, 'savings');
      expect(roundtrip.isDefault, true);
      expect(roundtrip.isSystem, true);
    });

    test('Account copyWith correctly updates isDefault and isSystem state', () {
      final account = Account(
        id: 'acc_002',
        name: 'Secondary Checking',
        balance: 1500.0,
        type: 'checking',
        color: const Color(0xFF10B981),
        isDefault: false,
        isSystem: false,
      );

      final updated = account.copyWith(isDefault: true, isSystem: true);
      expect(updated.isDefault, true);
      expect(updated.isSystem, true);
      expect(updated.id, 'acc_002');
      expect(updated.balance, 1500.0);

      final downgraded = updated.copyWith(isDefault: false, isSystem: false);
      expect(downgraded.isDefault, false);
      expect(downgraded.isSystem, false);
    });

    test('Credit card account computes used, available credit, utilization, and roundtrips billing days', () {
      final card = Account(
        id: 'cc_001',
        name: 'Visa Platinum',
        balance: -40000.0,
        type: 'credit',
        color: const Color(0xFF10B981),
        creditLimit: 200000.0,
        statementDay: 20,
        dueDay: 5,
      );

      expect(card.isCreditCard, true);
      expect(card.creditUsed, 40000.0);
      expect(card.availableCredit, 160000.0);
      expect(card.creditUtilization, closeTo(0.20, 0.0001));
      expect(card.nextDueDate, isNotNull);

      final roundtrip = Account.fromMap(card.toMap());
      expect(roundtrip.creditLimit, 200000.0);
      expect(roundtrip.statementDay, 20);
      expect(roundtrip.dueDay, 5);
      expect(roundtrip.creditUsed, 40000.0);
    });
  });
}
