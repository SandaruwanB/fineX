import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/db_helper.dart';

class Account {
  final String id;
  final String name;
  final double balance;
  final String type; // 'checking' | 'savings' | 'credit' | 'cash'
  final Color color;
  final bool isDefault;
  final bool isSystem;
  final double creditLimit;
  final int? statementDay; // 1–31
  final int? dueDay; // 1–31

  Account({
    required this.id,
    required this.name,
    required this.balance,
    required this.type,
    required this.color,
    this.isDefault = false,
    this.isSystem = false,
    this.creditLimit = 0.0,
    this.statementDay,
    this.dueDay,
  });

  bool get isCreditCard => type == 'credit';

  /// Amount currently owed on a credit card (positive number).
  /// Since expenses subtract from balance, negative balance = owed debt.
  double get creditUsed =>
      isCreditCard ? (balance < 0 ? balance.abs() : 0.0) : 0.0;

  /// Remaining available credit when [creditLimit] > 0.
  double get availableCredit {
    if (!isCreditCard || creditLimit <= 0) return 0.0;
    return (creditLimit - creditUsed).clamp(0.0, double.infinity);
  }

  /// Credit utilization ratio in [0.0, 1.0].
  double get creditUtilization {
    if (!isCreditCard || creditLimit <= 0) return 0.0;
    return (creditUsed / creditLimit).clamp(0.0, 1.0);
  }

  /// Computes the next upcoming due date from [dueDay] (1–31).
  DateTime? get nextDueDate {
    if (!isCreditCard || dueDay == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int clampDay(int year, int month, int day) {
      final lastDayOfMonth = DateTime(year, month + 1, 0).day;
      return day.clamp(1, lastDayOfMonth);
    }

    final thisMonthDue = DateTime(
      today.year,
      today.month,
      clampDay(today.year, today.month, dueDay!),
    );
    if (!thisMonthDue.isBefore(today)) {
      return thisMonthDue;
    }
    final nextMonthYear = today.month == 12 ? today.year + 1 : today.year;
    final nextMonth = today.month == 12 ? 1 : today.month + 1;
    return DateTime(
      nextMonthYear,
      nextMonth,
      clampDay(nextMonthYear, nextMonth, dueDay!),
    );
  }

  Account copyWith({
    String? id,
    String? name,
    double? balance,
    String? type,
    Color? color,
    bool? isDefault,
    bool? isSystem,
    double? creditLimit,
    int? statementDay,
    bool clearStatementDay = false,
    int? dueDay,
    bool clearDueDay = false,
  }) {
    return Account(
      id: id ?? this.id,
      name: name ?? this.name,
      balance: balance ?? this.balance,
      type: type ?? this.type,
      color: color ?? this.color,
      isDefault: isDefault ?? this.isDefault,
      isSystem: isSystem ?? this.isSystem,
      creditLimit: creditLimit ?? this.creditLimit,
      statementDay:
          clearStatementDay ? null : (statementDay ?? this.statementDay),
      dueDay: clearDueDay ? null : (dueDay ?? this.dueDay),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'balance': balance,
      'type': type,
      'color': color.toARGB32(),
      'is_default': isDefault ? 1 : 0,
      'is_system': isSystem ? 1 : 0,
      'credit_limit': creditLimit,
      'statement_day': statementDay,
      'due_day': dueDay,
    };
  }

  factory Account.fromMap(Map<String, dynamic> map) {
    return Account(
      id: map['id'] as String,
      name: map['name'] as String,
      balance: (map['balance'] as num).toDouble(),
      type: map['type'] as String,
      color: Color(map['color'] as int),
      isDefault: map['is_default'] == 1 || map['is_default'] == true,
      isSystem: map['is_system'] == 1 || map['is_system'] == true,
      creditLimit: (map['credit_limit'] as num?)?.toDouble() ?? 0.0,
      statementDay: (map['statement_day'] as num?)?.toInt(),
      dueDay: (map['due_day'] as num?)?.toInt(),
    );
  }
}

class AccountsNotifier extends StateNotifier<List<Account>> {
  AccountsNotifier() : super([]) {
    loadAccounts();
  }

  static final List<Account> _initialAccounts = [
    Account(
      id: 'cash_wallet',
      name: 'Cash Wallet',
      balance: 0.0,
      type: 'cash',
      color: const Color(0xFF10B981),
      isDefault: true,
      isSystem: true,
    ),
    Account(
      id: 'main_bank',
      name: 'Main Bank',
      balance: 0.0,
      type: 'checking',
      color: const Color(0xFF3B82F6),
      isDefault: false,
      isSystem: true,
    ),
    Account(
      id: 'savings_account',
      name: 'Savings Account',
      balance: 0.0,
      type: 'savings',
      color: const Color(0xFFF59E0B),
      isDefault: false,
      isSystem: true,
    ),
  ];

  Future<void> loadAccounts() async {
    final list = await DbHelper.getAccounts();
    if (list.isEmpty) {
      for (var acc in _initialAccounts) {
        await DbHelper.insertAccount(acc.toMap());
      }
      state = _initialAccounts;
    } else {
      final loaded = list.map((item) => Account.fromMap(item)).toList();
      // Ensure at least one account is marked default if list is not empty
      if (loaded.isNotEmpty && !loaded.any((a) => a.isDefault)) {
        final firstId = loaded.first.id;
        await DbHelper.setDefaultAccount(firstId);
        state = loaded.map((a) => a.id == firstId ? a.copyWith(isDefault: true) : a).toList();
      } else {
        state = loaded;
      }
    }
  }

  Future<void> setDefaultAccount(String id) async {
    await DbHelper.setDefaultAccount(id);
    state = state.map((acc) => acc.copyWith(isDefault: acc.id == id)).toList();
  }

  Future<void> addAccount(
    String name,
    double balance,
    String type,
    Color color, {
    bool isDefault = false,
    double creditLimit = 0.0,
    int? statementDay,
    int? dueDay,
  }) async {
    final willBeDefault = isDefault || state.isEmpty;
    final newAccount = Account(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      balance: balance,
      type: type,
      color: color,
      isDefault: willBeDefault,
      isSystem: false,
      creditLimit: type == 'credit' ? creditLimit : 0.0,
      statementDay: type == 'credit' ? statementDay : null,
      dueDay: type == 'credit' ? dueDay : null,
    );

    if (willBeDefault && state.isNotEmpty) {
      // Set all other accounts as non-default in DB
      await DbHelper.setDefaultAccount(newAccount.id);
    }

    await DbHelper.insertAccount(newAccount.toMap());

    if (willBeDefault) {
      state = [
        ...state.map((a) => a.copyWith(isDefault: false)),
        newAccount,
      ];
    } else {
      state = [...state, newAccount];
    }
  }

  Future<void> updateAccount({
    required String id,
    required String name,
    required String type,
    required Color color,
    double? balance,
    bool? isDefault,
    double? creditLimit,
    int? statementDay,
    bool clearStatementDay = false,
    int? dueDay,
    bool clearDueDay = false,
  }) async {
    final existingIndex = state.indexWhere((acc) => acc.id == id);
    if (existingIndex == -1) return;

    final existing = state[existingIndex];
    final bool updatedDefault = isDefault ?? existing.isDefault;
    final double updatedBalance = balance ?? existing.balance;
    final bool isCredit = type == 'credit';
    final double updatedCreditLimit =
        isCredit ? (creditLimit ?? existing.creditLimit) : 0.0;
    final int? updatedStatementDay = !isCredit || clearStatementDay
        ? null
        : (statementDay ?? existing.statementDay);
    final int? updatedDueDay = !isCredit || clearDueDay
        ? null
        : (dueDay ?? existing.dueDay);

    final updated = existing.copyWith(
      name: name,
      type: type,
      color: color,
      balance: updatedBalance,
      isDefault: updatedDefault,
      creditLimit: updatedCreditLimit,
      statementDay: updatedStatementDay,
      clearStatementDay: updatedStatementDay == null,
      dueDay: updatedDueDay,
      clearDueDay: updatedDueDay == null,
    );

    final Map<String, dynamic> dbData = {
      'name': name,
      'type': type,
      'color': color.toARGB32(),
      'balance': updatedBalance,
      'is_default': updatedDefault ? 1 : 0,
      'is_system': existing.isSystem ? 1 : 0,
      'credit_limit': updatedCreditLimit,
      'statement_day': updatedStatementDay,
      'due_day': updatedDueDay,
    };

    if (updatedDefault && !existing.isDefault) {
      await DbHelper.setDefaultAccount(id);
      await DbHelper.updateAccount(id, dbData);
      state = state.map((a) {
        if (a.id == id) {
          return updated;
        } else {
          return a.copyWith(isDefault: false);
        }
      }).toList();
    } else {
      await DbHelper.updateAccount(id, dbData);
      final updatedList = List<Account>.from(state);
      updatedList[existingIndex] = updated;
      state = updatedList;
    }
  }

  Future<void> deleteAccount(String id) async {
    final target = state.firstWhere((acc) => acc.id == id, orElse: () => state.first);
    final wasDefault = target.isDefault;

    await DbHelper.deleteAccount(id);
    final remaining = state.where((acc) => acc.id != id).toList();

    if (wasDefault && remaining.isNotEmpty) {
      final newDefaultId = remaining.first.id;
      await DbHelper.setDefaultAccount(newDefaultId);
      state = remaining.map((a) => a.id == newDefaultId ? a.copyWith(isDefault: true) : a).toList();
    } else {
      state = remaining;
    }
  }

  void refreshFromDatabase(List<Account> loadedAccounts) {
    state = loadedAccounts;
  }
}

final accountsProvider = StateNotifierProvider<AccountsNotifier, List<Account>>((ref) {
  return AccountsNotifier();
});
