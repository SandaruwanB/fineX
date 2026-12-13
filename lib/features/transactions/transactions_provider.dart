import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/db_helper.dart';
import '../accounts/accounts_provider.dart';
import 'transaction_model.dart';

class TransactionsNotifier extends StateNotifier<List<Transaction>> {
  final Ref _ref;

  TransactionsNotifier(this._ref) : super([]) {
    loadTransactions();
  }

  Future<void> loadTransactions() async {
    // Bulk-fetch transactions and splits in 2 queries instead of N+1 queries
    final results = await Future.wait([
      DbHelper.getTransactions(),
      DbHelper.getAllTransactionSplits(),
    ]);
    final txList = results[0];
    final allSplits = results[1];

    final Map<String, List<TransactionSplit>> splitsByTxId = {};
    for (final splitMap in allSplits) {
      final split = TransactionSplit.fromMap(splitMap);
      splitsByTxId.putIfAbsent(split.transactionId, () => []).add(split);
    }

    state = txList.map((txMap) {
      final txId = txMap['id'] as String;
      return Transaction.fromMap(txMap, splits: splitsByTxId[txId] ?? const []);
    }).toList();
  }

  Future<void> addTransaction({
    required String flowDirection,
    required String transactionType,
    required double amount,
    String? categoryId,
    required String accountId,
    String? transferTargetAccountId,
    required double baseCurrencyAmount,
    required double exchangeRate,
    required DateTime timestamp,
    String? description,
    bool isTaxDeductible = false,
    List<TransactionSplit> splits = const [],
  }) async {
    final transactionId = DateTime.now().microsecondsSinceEpoch.toString();
    final mappedSplits =
        splits.map((s) => s.copyWith(transactionId: transactionId)).toList();
    final effectiveSplits = mappedSplits.isNotEmpty
        ? mappedSplits
        : (categoryId != null
            ? [
                TransactionSplit(
                  id: '${transactionId}_default_split',
                  transactionId: transactionId,
                  categoryId: categoryId,
                  amount: amount,
                  flowDirection: flowDirection,
                  description: description,
                ),
              ]
            : const <TransactionSplit>[]);

    final transaction = Transaction(
      id: transactionId,
      flowDirection: flowDirection,
      transactionType: transactionType,
      amount: amount,
      categoryId: categoryId,
      accountId: accountId,
      transferTargetAccountId: transferTargetAccountId,
      baseCurrencyAmount: baseCurrencyAmount,
      exchangeRate: exchangeRate,
      timestamp: timestamp,
      description: description,
      isTaxDeductible: isTaxDeductible,
      splits: effectiveSplits,
    );

    await DbHelper.insertTransactionWithReconciliation(
      transaction.toMap(),
      mappedSplits.map((s) => s.toMap()).toList(),
    );

    // Patch in-memory state immediately (descending by timestamp) to avoid full-table reload
    final updated = [transaction, ...state]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    state = updated;

    await _ref.read(accountsProvider.notifier).loadAccounts();
  }

  Future<void> updateTransaction({
    required String id,
    required String flowDirection,
    required String transactionType,
    required double amount,
    String? categoryId,
    required String accountId,
    String? transferTargetAccountId,
    required double baseCurrencyAmount,
    required double exchangeRate,
    required DateTime timestamp,
    String? description,
    bool isTaxDeductible = false,
    List<TransactionSplit> splits = const [],
  }) async {
    final mappedSplits =
        splits.map((s) => s.copyWith(transactionId: id)).toList();
    final effectiveSplits = mappedSplits.isNotEmpty
        ? mappedSplits
        : (categoryId != null
            ? [
                TransactionSplit(
                  id: '${id}_default_split',
                  transactionId: id,
                  categoryId: categoryId,
                  amount: amount,
                  flowDirection: flowDirection,
                  description: description,
                ),
              ]
            : const <TransactionSplit>[]);

    final transaction = Transaction(
      id: id,
      flowDirection: flowDirection,
      transactionType: transactionType,
      amount: amount,
      categoryId: categoryId,
      accountId: accountId,
      transferTargetAccountId: transferTargetAccountId,
      baseCurrencyAmount: baseCurrencyAmount,
      exchangeRate: exchangeRate,
      timestamp: timestamp,
      description: description,
      isTaxDeductible: isTaxDeductible,
      splits: effectiveSplits,
    );

    await DbHelper.updateTransactionWithReconciliation(
      transaction.toMap(),
      mappedSplits.map((s) => s.toMap()).toList(),
    );

    // Patch in-memory state immediately instead of reloading all rows
    final updated = state.map((tx) => tx.id == id ? transaction : tx).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    state = updated;

    await _ref.read(accountsProvider.notifier).loadAccounts();
  }

  Future<void> deleteTransaction(String id) async {
    // Optimistically remove synchronously so Dismissible widgets leave the tree immediately
    state = state.where((tx) => tx.id != id).toList();

    await DbHelper.deleteTransactionWithReconciliation(id);

    await _ref.read(accountsProvider.notifier).loadAccounts();
  }

  Future<double> getNetCashFlow(DateTime start, DateTime end) async {
    return await DbHelper.getNetCashFlow(
      start.toIso8601String(),
      end.toIso8601String(),
    );
  }

  Future<List<Map<String, dynamic>>> getCategoryBreakdown(DateTime start, DateTime end) async {
    return await DbHelper.getCategoryBreakdown(
      start.toIso8601String(),
      end.toIso8601String(),
    );
  }
}

final transactionsProvider = StateNotifierProvider<TransactionsNotifier, List<Transaction>>((ref) {
  return TransactionsNotifier(ref);
});
