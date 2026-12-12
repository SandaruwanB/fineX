import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../transactions_provider.dart';
import '../transaction_model.dart';
import 'add_transaction_modal.dart';
import '../../categories/categories_provider.dart';
import '../../accounts/accounts_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

enum HistoryTimeHorizon {
  pastYear,
  thisYear,
  thisMonth,
  allTime,
  custom,
}

class TransactionsHistoryPage extends ConsumerStatefulWidget {
  const TransactionsHistoryPage({super.key});

  @override
  ConsumerState<TransactionsHistoryPage> createState() =>
      _TransactionsHistoryPageState();
}

class _TransactionsHistoryPageState
    extends ConsumerState<TransactionsHistoryPage> {
  HistoryTimeHorizon _selectedHorizon = HistoryTimeHorizon.pastYear;
  DateTimeRange? _customDateRange;
  String _selectedFlow = 'ALL'; // 'ALL', 'INFLOW', 'OUTFLOW', 'TRANSFER'
  String? _selectedAccountId; // null = All accounts
  String? _selectedDateKey; // null = All days, or 'yyyy-MM-dd'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchExpanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await ref.read(accountsProvider.notifier).loadAccounts();
    await ref.read(categoriesProvider.notifier).loadCategories();
    await ref.read(transactionsProvider.notifier).loadTransactions();
  }

  Future<void> _exportLedger(
    List<Transaction> filteredTxs,
    List<AppCategory> categories,
    List<Account> accounts,
    String baseCurrency,
  ) async {
    HapticFeedback.lightImpact();
    if (filteredTxs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No transactions available to export.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln('fineX Transaction Ledger Statement');
    buffer.writeln(
      'Generated on: ${DateTime.now().toIso8601String().substring(0, 19).replaceAll('T', ' ')}',
    );
    buffer.writeln('Currency: $baseCurrency');
    buffer.writeln('Filter Horizon: ${_getHorizonTitle(_selectedHorizon)}');
    buffer.writeln('Flow Type: $_selectedFlow');
    buffer.writeln('----------------------------------------------------');
    buffer.writeln('Date,Time,Type,Description,Category,Account,Amount,Flow');

    for (final tx in filteredTxs) {
      final cat = categories.firstWhere(
        (c) => c.id == tx.categoryId,
        orElse: () => AppCategory(
          id: '',
          name: tx.flowDirection == 'TRANSFER' ? 'Transfer' : 'General',
          icon: Icons.payments_rounded,
          spent: 0,
          budget: 0,
          color: Colors.grey,
          categoryType: 'EXPENSE',
        ),
      );
      final acc = accounts.firstWhere(
        (a) => a.id == tx.accountId,
        orElse: () => Account(
          id: '',
          name: 'Unknown Account',
          balance: 0,
          type: 'checking',
          color: Colors.grey,
        ),
      );

      final dateStr = DateFormat('yyyy-MM-dd').format(tx.timestamp);
      final timeStr = DateFormat('HH:mm').format(tx.timestamp);
      final desc = (tx.description ?? cat.name).replaceAll(',', ' ');
      final flow = tx.flowDirection == 'INFLOW'
          ? 'Credit'
          : (tx.flowDirection == 'TRANSFER' ? 'Transfer' : 'Debit');

      buffer.writeln(
        '$dateStr,$timeStr,$flow,"$desc","${cat.name}","${acc.name}",${tx.amount.toStringAsFixed(2)},${tx.flowDirection}',
      );
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/fineX_transactions_${DateTime.now().millisecondsSinceEpoch}.csv',
      );
      await file.writeAsString(buffer.toString());

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'fineX Ledger Statement Export (${filteredTxs.length} records)',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export statement: $e')),
        );
      }
    }
  }

  String _getHorizonTitle(HistoryTimeHorizon horizon) {
    final now = DateTime.now();
    switch (horizon) {
      case HistoryTimeHorizon.pastYear:
        return 'Past 1 Year';
      case HistoryTimeHorizon.thisYear:
        return 'Year ${now.year}';
      case HistoryTimeHorizon.thisMonth:
        return DateFormat('MMMM').format(now);
      case HistoryTimeHorizon.allTime:
        return 'All Time';
      case HistoryTimeHorizon.custom:
        if (_customDateRange != null) {
          final s = DateFormat('dd MMM').format(_customDateRange!.start);
          final e = DateFormat('dd MMM').format(_customDateRange!.end);
          return '$s - $e';
        }
        return 'Custom Range';
    }
  }

  void _showHorizonPicker(bool isDark) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    final options = <(HistoryTimeHorizon, String, String)>[
      (HistoryTimeHorizon.thisMonth, 'This Month', DateFormat('MMMM yyyy').format(now)),
      (HistoryTimeHorizon.pastYear, 'Past 1 Year', 'Last 365 days'),
      (HistoryTimeHorizon.thisYear, 'Year ${now.year}', 'Jan 1 – Dec 31'),
      (HistoryTimeHorizon.allTime, 'All Time', 'Complete ledger history'),
      (HistoryTimeHorizon.custom, 'Custom Date Range', 'Pick start and end dates'),
    ];

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        includeKeyboardInset: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Time Period',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ...options.map((opt) {
              final isSelected = _selectedHorizon == opt.$1;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx);
                      if (opt.$1 == HistoryTimeHorizon.custom) {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2015),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                          initialDateRange: _customDateRange ??
                              DateTimeRange(
                                start: DateTime.now()
                                    .subtract(const Duration(days: 30)),
                                end: DateTime.now(),
                              ),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _customDateRange = picked;
                            _selectedHorizon = HistoryTimeHorizon.custom;
                          });
                        }
                      } else {
                        setState(() => _selectedHorizon = opt.$1);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppModalSheet.secondarySurfaceColor(isDark)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? emerald.withValues(alpha: 0.6)
                              : AppModalSheet.borderColor(isDark),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt.$2,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  opt.$3,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Icon(Icons.check_rounded, size: 19, color: emerald),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showAccountFilterSheet(List<Account> accounts, bool isDark) {
    HapticFeedback.selectionClick();
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        maxHeightFactor: 0.65,
        includeKeyboardInset: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filter by Account',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Material(
                type: MaterialType.transparency,
                child: ListView(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildAccountFilterOption(
                      ctx: ctx,
                      id: null,
                      name: 'All Accounts',
                      subtitle: '${accounts.length} active accounts',
                      isDark: isDark,
                      emerald: emerald,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                    ),
                    ...accounts.map(
                      (acc) => _buildAccountFilterOption(
                        ctx: ctx,
                        id: acc.id,
                        name: acc.name,
                        subtitle: acc.type.toUpperCase(),
                        isDark: isDark,
                        emerald: emerald,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountFilterOption({
    required BuildContext ctx,
    required String? id,
    required String name,
    required String subtitle,
    required bool isDark,
    required Color emerald,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final isSelected = _selectedAccountId == id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedAccountId = id);
          Navigator.pop(ctx);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: isSelected
                ? AppModalSheet.secondarySurfaceColor(isDark)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? emerald.withValues(alpha: 0.6)
                  : AppModalSheet.borderColor(isDark),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: textMuted),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(Icons.check_rounded, size: 19, color: emerald),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmDeleteDialog(Transaction tx, AppCategory cat) async {
    HapticFeedback.lightImpact();
    return await showDialog<bool>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Delete Transaction?',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            content: Text(
              'Are you sure you want to delete "${tx.description ?? cat.name}"? Your account balance will be updated automatically.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogCtx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.dangerRed,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(84, 42),
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showTransactionDetail(
    Transaction tx,
    AppCategory cat,
    Account acc,
    Account? targetAcc,
    bool isDark,
  ) {
    final isCredit = tx.flowDirection == 'INFLOW';
    final isTransfer = tx.flowDirection == 'TRANSFER';
    final borderColor = AppModalSheet.borderColor(isDark);
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        includeKeyboardInset: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppModalSheet.secondarySurfaceColor(isDark),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(cat.icon, color: textPrimary, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tx.description ?? cat.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${DateFormat('dd MMM yyyy, HH:mm').format(tx.timestamp)} • ${acc.name}',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  CurrencyDisplay(
                    amount: isCredit ? tx.amount : (isTransfer ? tx.amount : -tx.amount),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: isCredit ? emerald : textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: borderColor),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Reference',
                tx.id.substring(0, tx.id.length > 8 ? 8 : tx.id.length).toUpperCase(),
                textPrimary,
                textMuted,
              ),
              _buildDetailRow(
                'Type',
                isCredit ? 'Income' : (isTransfer ? 'Transfer' : 'Expense'),
                textPrimary,
                textMuted,
              ),
              if (!isTransfer)
                _buildDetailRow('Category', cat.name, textPrimary, textMuted),
              _buildDetailRow(
                isTransfer ? 'From Account' : 'Account',
                acc.name,
                textPrimary,
                textMuted,
              ),
              if (targetAcc != null)
                _buildDetailRow('To Account', targetAcc.name, textPrimary, textMuted),
              if (tx.isTaxDeductible)
                _buildDetailRow('Tax Status', 'Tax Deductible', emerald, textMuted),
              if (tx.splits.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Split Allocations',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                ...tx.splits.map(
                  (s) => Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppModalSheet.secondarySurfaceColor(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.description ?? 'Split Allocation',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                        CurrencyDisplay(
                          amount: s.amount,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final confirmed = await _confirmDeleteDialog(tx, cat);
                        if (confirmed) {
                          await ref
                              .read(transactionsProvider.notifier)
                              .deleteTransaction(tx.id);
                        }
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppTheme.dangerRed,
                      ),
                      label: const Text(
                        'Delete',
                        style: TextStyle(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: AppTheme.dangerRed.withValues(alpha: 0.6),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        minimumSize: const Size(double.infinity, 48),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        showAppModalSheet<void>(
                          context: context,
                          builder: (_) =>
                              AddTransactionModal(existingTransaction: tx),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text(
                        'Edit',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: emerald,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        minimumSize: const Size(double.infinity, 48),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value,
    Color textPrimary,
    Color textMuted,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final transactions = ref.watch(transactionsProvider);
    final categories = ref.watch(categoriesProvider);
    final accounts = ref.watch(accountsProvider);
    final baseCurrency = ref.watch(baseCurrencyProvider);

    final bgColor = isDark ? _kDarkBg : _kLightBg;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFDCE3EC);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;

    final now = DateTime.now();

    // 1. Time + Account scoped transactions
    final List<Transaction> scopedTxs = transactions.where((tx) {
      if (_selectedAccountId != null &&
          tx.accountId != _selectedAccountId &&
          tx.transferTargetAccountId != _selectedAccountId) {
        return false;
      }

      switch (_selectedHorizon) {
        case HistoryTimeHorizon.pastYear:
          final oneYearAgo = now.subtract(const Duration(days: 365));
          return tx.timestamp.isAfter(oneYearAgo);
        case HistoryTimeHorizon.thisYear:
          return tx.timestamp.year == now.year;
        case HistoryTimeHorizon.thisMonth:
          return tx.timestamp.year == now.year &&
              tx.timestamp.month == now.month;
        case HistoryTimeHorizon.allTime:
          return true;
        case HistoryTimeHorizon.custom:
          if (_customDateRange != null) {
            final start = DateTime(
              _customDateRange!.start.year,
              _customDateRange!.start.month,
              _customDateRange!.start.day,
            );
            final end = DateTime(
              _customDateRange!.end.year,
              _customDateRange!.end.month,
              _customDateRange!.end.day,
              23,
              59,
              59,
            );
            return tx.timestamp.isAfter(start.subtract(const Duration(seconds: 1))) &&
                tx.timestamp.isBefore(end.add(const Duration(seconds: 1)));
          }
          return true;
      }
    }).toList();

    // Summary metrics for the scoped period
    double periodCredits = 0.0;
    double periodDebits = 0.0;
    int inflowCount = 0;
    int outflowCount = 0;
    int transferCount = 0;

    for (final tx in scopedTxs) {
      if (tx.flowDirection == 'INFLOW') {
        periodCredits += tx.amount;
        inflowCount++;
      } else if (tx.flowDirection == 'OUTFLOW') {
        periodDebits += tx.amount;
        outflowCount++;
      } else if (tx.flowDirection == 'TRANSFER') {
        transferCount++;
      }
    }
    final double netPeriodFlow = periodCredits - periodDebits;

    // 2. Flow + Search filtered transactions
    final List<Transaction> displayedTxs = scopedTxs.where((tx) {
      if (_selectedFlow != 'ALL' && tx.flowDirection != _selectedFlow) {
        return false;
      }

      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final desc = (tx.description ?? '').toLowerCase();
        final cat = categories.firstWhere(
          (c) => c.id == tx.categoryId,
          orElse: () => AppCategory(
            id: '',
            name: '',
            icon: Icons.help,
            spent: 0,
            budget: 0,
            color: Colors.grey,
            categoryType: 'EXPENSE',
          ),
        );
        final acc = accounts.firstWhere(
          (a) => a.id == tx.accountId,
          orElse: () => Account(
            id: '',
            name: '',
            balance: 0,
            type: 'checking',
            color: Colors.grey,
          ),
        );

        final matchesDesc = desc.contains(query);
        final matchesCat = cat.name.toLowerCase().contains(query);
        final matchesAcc = acc.name.toLowerCase().contains(query);
        final matchesAmount = tx.amount.toString().contains(query);

        if (!matchesDesc && !matchesCat && !matchesAcc && !matchesAmount) {
          return false;
        }
      }

      return true;
    }).toList();

    // 3. Group by calendar day
    final Map<String, List<Transaction>> groupedTxs = {};
    for (final tx in displayedTxs) {
      final dateKey = DateFormat('yyyy-MM-dd').format(tx.timestamp);
      groupedTxs.putIfAbsent(dateKey, () => []).add(tx);
    }

    final sortedDateKeys = groupedTxs.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    // Build horizontal day-by-day strip (Today going right day-by-day + any older tx days)
    final todayDay = DateTime(now.year, now.month, now.day);
    final Set<String> stripKeySet = {};
    if (_selectedHorizon == HistoryTimeHorizon.custom && _customDateRange != null) {
      final endDay = DateTime(
        _customDateRange!.end.year,
        _customDateRange!.end.month,
        _customDateRange!.end.day,
      );
      final startDay = DateTime(
        _customDateRange!.start.year,
        _customDateRange!.start.month,
        _customDateRange!.start.day,
      );
      final totalDays = endDay.difference(startDay).inDays.clamp(0, 60);
      for (int i = 0; i <= totalDays; i++) {
        stripKeySet.add(
          DateFormat('yyyy-MM-dd').format(endDay.subtract(Duration(days: i))),
        );
      }
    } else {
      final int recentDays = _selectedHorizon == HistoryTimeHorizon.thisMonth
          ? now.day
          : 30;
      for (int i = 0; i < recentDays; i++) {
        stripKeySet.add(
          DateFormat('yyyy-MM-dd').format(todayDay.subtract(Duration(days: i))),
        );
      }
    }
    stripKeySet.addAll(sortedDateKeys);
    final List<String> dayStripKeys = stripKeySet.toList()
      ..sort((a, b) => b.compareTo(a));

    final String? effectiveDateKey =
        (_selectedDateKey != null && dayStripKeys.contains(_selectedDateKey))
            ? _selectedDateKey
            : null;

    final List<String> visibleDateKeys = effectiveDateKey != null
        ? (groupedTxs.containsKey(effectiveDateKey) ? [effectiveDateKey] : [])
        : sortedDateKeys;

    final selectedAccountName = _selectedAccountId == null
        ? 'All Accounts'
        : accounts
            .firstWhere(
              (a) => a.id == _selectedAccountId,
              orElse: () => Account(
                id: '',
                name: 'Account',
                balance: 0,
                type: 'checking',
                color: Colors.grey,
              ),
            )
            .name;

    final bottomClearance = MediaQuery.viewPaddingOf(context).bottom + 108;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/dashboard');
          }
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: bgColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: const AppBackButton(),
          title: Text(
            'Transactions',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: textPrimary,
            ),
          ),
          actions: [
            _buildHeaderIconButton(
              icon: _isSearchExpanded ? Icons.close_rounded : Icons.search_rounded,
              tooltip: 'Search Transactions',
              isDark: isDark,
              cardColor: cardColor,
              borderColor: borderColor,
              iconColor: textPrimary,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _isSearchExpanded = !_isSearchExpanded;
                  if (!_isSearchExpanded) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
            ),
            const SizedBox(width: 8),
            _buildHeaderIconButton(
              icon: Icons.ios_share_rounded,
              tooltip: 'Export CSV Statement',
              isDark: isDark,
              cardColor: cardColor,
              borderColor: borderColor,
              iconColor: textPrimary,
              onTap: () => _exportLedger(
                displayedTxs,
                categories,
                accounts,
                baseCurrency,
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: ResponsiveCenter(
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            color: emerald,
            backgroundColor: cardColor,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Expandable Search Bar
                        if (_isSearchExpanded) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Search note, category, account, or amount...',
                                hintStyle: TextStyle(
                                  fontSize: 13,
                                  color: textMuted,
                                ),
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  size: 19,
                                  color: textMuted,
                                ),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                          color: textMuted,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                              onChanged: (val) =>
                                  setState(() => _searchQuery = val.trim()),
                            ),
                          ),
                        ],

                        // Period Summary Card (matches Dashboard Hero Card)
                        _buildSummaryCard(
                          netPeriodFlow: netPeriodFlow,
                          periodCredits: periodCredits,
                          periodDebits: periodDebits,
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textMuted: textMuted,
                          emerald: emerald,
                        ),
                        const SizedBox(height: 14),

                        // Flow & Account Filter Strip
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              _buildFilterPill(
                                label: 'All (${scopedTxs.length})',
                                isSelected: _selectedFlow == 'ALL',
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                onTap: () => setState(() => _selectedFlow = 'ALL'),
                              ),
                              _buildFilterPill(
                                label: 'Income ($inflowCount)',
                                isSelected: _selectedFlow == 'INFLOW',
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                onTap: () => setState(() => _selectedFlow = 'INFLOW'),
                              ),
                              _buildFilterPill(
                                label: 'Expenses ($outflowCount)',
                                isSelected: _selectedFlow == 'OUTFLOW',
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                onTap: () => setState(() => _selectedFlow = 'OUTFLOW'),
                              ),
                              _buildFilterPill(
                                label: 'Transfers ($transferCount)',
                                isSelected: _selectedFlow == 'TRANSFER',
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                onTap: () => setState(() => _selectedFlow = 'TRANSFER'),
                              ),
                              if (accounts.length >= 2)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(11),
                                    onTap: () =>
                                        _showAccountFilterSheet(accounts, isDark),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _selectedAccountId != null
                                            ? emerald.withValues(alpha: 0.14)
                                            : cardColor,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: _selectedAccountId != null
                                              ? emerald.withValues(alpha: 0.6)
                                              : borderColor,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            selectedAccountName,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: _selectedAccountId != null
                                                  ? emerald
                                                  : textPrimary,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 15,
                                            color: _selectedAccountId != null
                                                ? emerald
                                                : textMuted,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Horizontal Day-by-Day Scroll Strip
                        _buildDayStrip(
                          dayStripKeys: dayStripKeys,
                          groupedTxs: groupedTxs,
                          effectiveDateKey: effectiveDateKey,
                          totalCount: displayedTxs.length,
                          todayDay: todayDay,
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textMuted: textMuted,
                          emerald: emerald,
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),

                // Empty State OR Grouped Date Cards
                if (visibleDateKeys.isEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, bottomClearance),
                    sliver: SliverToBoxAdapter(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 36,
                        ),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: borderColor),
                              ),
                              child: Icon(
                                Icons.receipt_long_rounded,
                                size: 22,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              effectiveDateKey != null
                                  ? 'No Activity on ${DateFormat('EEE, dd MMM').format(DateTime.parse(effectiveDateKey))}'
                                  : 'No Transactions Found',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'No entries match "$_searchQuery".'
                                  : (effectiveDateKey != null
                                      ? 'Scroll right to check other days or view all.'
                                      : 'No transactions recorded for the selected filters.'),
                              style: TextStyle(fontSize: 12.5, color: textMuted),
                              textAlign: TextAlign.center,
                            ),
                            if (effectiveDateKey != null) ...[
                              const SizedBox(height: 14),
                              InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedDateKey = null);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: emerald.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Show All Days',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: emerald,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, bottomClearance),
                    sliver: SliverList.builder(
                      itemCount: visibleDateKeys.length,
                      itemBuilder: (context, dateIndex) {
                        final dateKey = visibleDateKeys[dateIndex];
                        final txsOnDate = groupedTxs[dateKey]!;
                        final parsedDate = DateTime.parse(dateKey);

                        String dateHeader;
                        final todayDate = DateTime(now.year, now.month, now.day);
                        final txDate = DateTime(
                          parsedDate.year,
                          parsedDate.month,
                          parsedDate.day,
                        );
                        final diffDays = todayDate.difference(txDate).inDays;

                        if (diffDays == 0) {
                          dateHeader = 'Today';
                        } else if (diffDays == 1) {
                          dateHeader = 'Yesterday';
                        } else if (parsedDate.year == now.year) {
                          dateHeader = DateFormat('EEE, dd MMM').format(parsedDate);
                        } else {
                          dateHeader =
                              DateFormat('EEE, dd MMM yyyy').format(parsedDate);
                        }

                        // Daily net total (excluding transfers)
                        double dayNet = 0.0;
                        bool hasCashFlow = false;
                        for (final t in txsOnDate) {
                          if (t.flowDirection == 'INFLOW') {
                            dayNet += t.amount;
                            hasCashFlow = true;
                          } else if (t.flowDirection == 'OUTFLOW') {
                            dayNet -= t.amount;
                            hasCashFlow = true;
                          }
                        }

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      dateHeader.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.7,
                                        color: textMuted,
                                      ),
                                    ),
                                    if (hasCashFlow)
                                      CurrencyDisplay(
                                        amount: dayNet,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: dayNet > 0 ? emerald : textMuted,
                                        ),
                                      )
                                    else
                                      Text(
                                        '${txsOnDate.length} ${txsOnDate.length == 1 ? 'transfer' : 'transfers'}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              // Single Grouped Card for the Day
                              Container(
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: borderColor),
                                  boxShadow: isDark
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.03),
                                            blurRadius: 12,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(19),
                                  child: Column(
                                    children: List.generate(txsOnDate.length,
                                        (index) {
                                      final tx = txsOnDate[index];
                                      final isLast =
                                          index == txsOnDate.length - 1;
                                      final cat = categories.firstWhere(
                                        (c) => c.id == tx.categoryId,
                                        orElse: () => AppCategory(
                                          id: '',
                                          name: tx.flowDirection == 'TRANSFER'
                                              ? 'Transfer'
                                              : 'General',
                                          icon: tx.flowDirection == 'TRANSFER'
                                              ? Icons.swap_horiz_rounded
                                              : Icons.payments_rounded,
                                          spent: 0,
                                          budget: 0,
                                          color: emerald,
                                          categoryType: 'EXPENSE',
                                        ),
                                      );
                                      final acc = accounts.firstWhere(
                                        (a) => a.id == tx.accountId,
                                        orElse: () => Account(
                                          id: '',
                                          name: 'Primary Account',
                                          balance: 0,
                                          type: 'checking',
                                          color: Colors.grey,
                                        ),
                                      );
                                      final targetAcc =
                                          tx.transferTargetAccountId != null
                                              ? accounts.firstWhere(
                                                  (a) =>
                                                      a.id ==
                                                      tx.transferTargetAccountId,
                                                  orElse: () => Account(
                                                    id: '',
                                                    name: 'Destination Account',
                                                    balance: 0,
                                                    type: 'checking',
                                                    color: Colors.grey,
                                                  ),
                                                )
                                              : null;

                                      return Column(
                                        children: [
                                          Dismissible(
                                            key: ValueKey('hist_${tx.id}'),
                                            direction:
                                                DismissDirection.endToStart,
                                            dismissThresholds: const {
                                              DismissDirection.endToStart: 0.45,
                                            },
                                            confirmDismiss: (_) =>
                                                _confirmDeleteDialog(tx, cat),
                                            background: Container(
                                              alignment: Alignment.centerRight,
                                              padding: const EdgeInsets.only(
                                                right: 22,
                                              ),
                                              color: AppTheme.dangerRed
                                                  .withValues(alpha: 0.14),
                                              child: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: AppTheme.dangerRed,
                                                size: 20,
                                              ),
                                            ),
                                            onDismissed: (_) {
                                              ref
                                                  .read(transactionsProvider
                                                      .notifier)
                                                  .deleteTransaction(tx.id);
                                            },
                                            child: _buildTransactionRow(
                                              tx: tx,
                                              cat: cat,
                                              acc: acc,
                                              targetAcc: targetAcc,
                                              isDark: isDark,
                                              borderColor: borderColor,
                                              textPrimary: textPrimary,
                                              textMuted: textMuted,
                                              emerald: emerald,
                                            ),
                                          ),
                                          if (!isLast)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                left: 68,
                                                right: 16,
                                              ),
                                              child: Container(
                                                height: 1,
                                                color: borderColor,
                                              ),
                                            ),
                                        ],
                                      );
                                    }),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required double netPeriodFlow,
    required double periodCredits,
    required double periodDebits,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Net Cash Flow',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    CurrencyDisplay(
                      amount: netPeriodFlow,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: netPeriodFlow > 0
                            ? emerald
                            : (netPeriodFlow < 0
                                ? AppTheme.dangerRed
                                : textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: () => _showHorizonPicker(isDark),
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFF4F6F9),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: emerald,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _getHorizonTitle(_selectedHorizon),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: borderColor),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Income',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    CurrencyDisplay(
                      amount: periodCredits,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 30, color: borderColor),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spent',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    CurrencyDisplay(
                      amount: periodDebits,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill({
    required String label,
    required bool isSelected,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeText = isDark ? const Color(0xFF0B0D10) : Colors.white;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : cardColor,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isSelected ? activeBg : borderColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? activeText : textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTransactionRow({
    required Transaction tx,
    required AppCategory cat,
    required Account acc,
    required Account? targetAcc,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final isCredit = tx.flowDirection == 'INFLOW';
    final isTransfer = tx.flowDirection == 'TRANSFER';

    final subtitleText = isTransfer && targetAcc != null
        ? '${acc.name} → ${targetAcc.name} • ${DateFormat('HH:mm').format(tx.timestamp)}'
        : '${acc.name} • ${DateFormat('HH:mm').format(tx.timestamp)}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          _showTransactionDetail(tx, cat, acc, targetAcc, isDark);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : const Color(0xFFF4F6F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  cat.icon,
                  size: 18,
                  color: isCredit ? emerald : textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.description ?? cat.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subtitleText,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (tx.splits.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.07)
                                  : const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${tx.splits.length} splits',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: textMuted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              CurrencyDisplay(
                amount: isCredit
                    ? tx.amount
                    : (isTransfer ? tx.amount : -tx.amount),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: isCredit
                      ? emerald
                      : (isTransfer ? textMuted : textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayStrip({
    required List<String> dayStripKeys,
    required Map<String, List<Transaction>> groupedTxs,
    required String? effectiveDateKey,
    required int totalCount,
    required DateTime todayDay,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeText = isDark ? const Color(0xFF0B0D10) : Colors.white;
    final activeMuted = isDark
        ? const Color(0xFF475569)
        : Colors.white.withValues(alpha: 0.72);

    return SizedBox(
      height: 68,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: dayStripKeys.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final isSelected = effectiveDateKey == null;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedDateKey = null);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 58,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? activeBg : cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? activeBg : borderColor,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'ALL',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: isSelected ? activeMuted : textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$totalCount',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isSelected ? activeText : textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'DAYS',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: isSelected ? activeMuted : textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final key = dayStripKeys[index - 1];
          final date = DateTime.parse(key);
          final isSelected = effectiveDateKey == key;
          final hasTxs = groupedTxs.containsKey(key);
          final diffDays = todayDay.difference(date).inDays;

          final String topLabel = diffDays == 0
              ? 'TODAY'
              : (diffDays == 1
                  ? 'YEST'
                  : DateFormat('EEE').format(date).toUpperCase());

          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedDateKey = key);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: isSelected ? activeBg : cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? activeBg : borderColor,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    topLabel,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: isSelected ? activeMuted : textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isSelected ? activeText : textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        DateFormat('MMM').format(date).toUpperCase(),
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? activeMuted : textMuted,
                        ),
                      ),
                      if (hasTxs) ...[
                        const SizedBox(width: 3),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
