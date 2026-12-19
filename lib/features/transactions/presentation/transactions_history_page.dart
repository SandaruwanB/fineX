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

class TransactionsHistoryPage extends ConsumerStatefulWidget {
  const TransactionsHistoryPage({super.key});

  @override
  ConsumerState<TransactionsHistoryPage> createState() =>
      _TransactionsHistoryPageState();
}

class _TransactionsHistoryPageState
    extends ConsumerState<TransactionsHistoryPage> {
  String _selectedFlow = 'ALL'; // 'ALL', 'INFLOW', 'OUTFLOW', 'TRANSFER'
  String? _selectedAccountId; // null = All accounts
  DateTimeRange? _customDateRange; // non-null = Date Range filter active
  String? _pinnedSingleDateKey; // keeps manually picked older dates in strip
  String _searchQuery = '';
  bool _isSearchExpanded = false;
  int _currentDayIndex = 0; // 0 = Today (default)

  final TextEditingController _searchController = TextEditingController();
  final PageController _dayPageController = PageController(initialPage: 0);
  final ScrollController _dayStripScrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _dayPageController.dispose();
    _dayStripScrollController.dispose();
    super.dispose();
  }

  void _scrollStripToIndex(int index) {
    if (!_dayStripScrollController.hasClients) return;
    const itemExtent = 54.0; // 48px pill + 6px gap
    final viewportWidth = _dayStripScrollController.position.viewportDimension;
    final targetOffset =
        (index * itemExtent) - (viewportWidth / 2) + (itemExtent / 2);
    final clamped = targetOffset.clamp(
      0.0,
      _dayStripScrollController.position.maxScrollExtent,
    );
    _dayStripScrollController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _selectDay(int index) {
    if (_customDateRange == null && _currentDayIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _customDateRange = null;
      _currentDayIndex = index;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_dayPageController.hasClients) {
        _dayPageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
      _scrollStripToIndex(index);
    });
  }

  void _showDateFilterSheet(List<String> currentDayKeys, bool isDark) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final todayDay = DateTime(now.year, now.month, now.day);
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final borderColor = AppModalSheet.borderColor(isDark);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);

    void applyRange(DateTime start, DateTime end) {
      HapticFeedback.selectionClick();
      setState(() {
        _customDateRange = DateTimeRange(start: start, end: end);
      });
    }

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        includeKeyboardInset: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Filter by Date',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: textPrimary,
                  ),
                ),
                if (_customDateRange != null)
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx);
                      setState(() => _customDateRange = null);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Text(
                        'Clear',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: emerald,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // 1. Pick Single Date
            _buildDateSheetAction(
              icon: Icons.event_rounded,
              title: 'Jump to Specific Date',
              subtitle: 'Open a single day directly',
              secondarySurface: secondarySurface,
              borderColor: borderColor,
              textPrimary: textPrimary,
              textMuted: textMuted,
              emerald: emerald,
              onTap: () async {
                Navigator.pop(ctx);
                final initial = _currentDayIndex < currentDayKeys.length
                    ? DateTime.parse(currentDayKeys[_currentDayIndex])
                    : todayDay;
                final picked = await showDatePicker(
                  context: context,
                  initialDate: initial.isAfter(todayDay) ? todayDay : initial,
                  firstDate: DateTime(2015),
                  lastDate: todayDay,
                );
                if (picked != null && mounted) {
                  final pickedKey = DateFormat('yyyy-MM-dd').format(picked);
                  final updatedSet = {...currentDayKeys, pickedKey};
                  final updatedList = updatedSet.toList()
                    ..sort((a, b) => b.compareTo(a));
                  final targetIndex = updatedList.indexOf(pickedKey);

                  setState(() {
                    _customDateRange = null;
                    _pinnedSingleDateKey = pickedKey;
                    _currentDayIndex = targetIndex >= 0 ? targetIndex : 0;
                  });
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_dayPageController.hasClients && targetIndex >= 0) {
                      _dayPageController.jumpToPage(targetIndex);
                    }
                    if (targetIndex >= 0) {
                      _scrollStripToIndex(targetIndex);
                    }
                  });
                }
              },
            ),
            const SizedBox(height: 8),

            // 2. Pick Custom Date Range
            _buildDateSheetAction(
              icon: Icons.date_range_rounded,
              title: 'Custom Date Range',
              subtitle: _customDateRange != null
                  ? '${DateFormat('dd MMM yyyy').format(_customDateRange!.start)} – ${DateFormat('dd MMM yyyy').format(_customDateRange!.end)}'
                  : 'Select start and end dates',
              secondarySurface: secondarySurface,
              borderColor: borderColor,
              textPrimary: textPrimary,
              textMuted: textMuted,
              emerald: emerald,
              isHighlighted: _customDateRange != null,
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2015),
                  lastDate: todayDay,
                  initialDateRange: _customDateRange ??
                      DateTimeRange(
                        start: todayDay.subtract(const Duration(days: 6)),
                        end: todayDay,
                      ),
                );
                if (picked != null && mounted) {
                  applyRange(picked.start, picked.end);
                }
              },
            ),
            const SizedBox(height: 14),

            Text(
              'QUICK RANGES',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildQuickRangeChip(
                    label: 'Last 7 Days',
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    onTap: () {
                      Navigator.pop(ctx);
                      applyRange(
                        todayDay.subtract(const Duration(days: 6)),
                        todayDay,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildQuickRangeChip(
                    label: 'This Month',
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    onTap: () {
                      Navigator.pop(ctx);
                      applyRange(
                        DateTime(todayDay.year, todayDay.month, 1),
                        todayDay,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildQuickRangeChip(
                    label: 'Last 30 Days',
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    onTap: () {
                      Navigator.pop(ctx);
                      applyRange(
                        todayDay.subtract(const Duration(days: 29)),
                        todayDay,
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateSheetAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    bool isHighlighted = false,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: secondarySurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isHighlighted ? emerald.withValues(alpha: 0.65) : borderColor,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: emerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: emerald),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 19, color: textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickRangeChip({
    required String label,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: secondarySurface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: borderColor),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
      ),
    );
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
                    amount: isCredit
                        ? tx.amount
                        : (isTransfer ? tx.amount : -tx.amount),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: isCredit
                          ? emerald
                          : (isTransfer ? textPrimary : AppTheme.dangerRed),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: borderColor),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Reference',
                tx.id
                    .substring(0, tx.id.length > 8 ? 8 : tx.id.length)
                    .toUpperCase(),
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
                _buildDetailRow(
                  'To Account',
                  targetAcc.name,
                  textPrimary,
                  textMuted,
                ),
              if (tx.isTaxDeductible)
                _buildDetailRow(
                  'Tax Status',
                  'Tax Deductible',
                  emerald,
                  textMuted,
                ),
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
    final todayDay = DateTime(now.year, now.month, now.day);

    // 1. Account + Flow + Search filtered transactions
    final List<Transaction> filteredTxs = transactions.where((tx) {
      if (_selectedAccountId != null &&
          tx.accountId != _selectedAccountId &&
          tx.transferTargetAccountId != _selectedAccountId) {
        return false;
      }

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

    // 2. Group filtered transactions by calendar day
    final Map<String, List<Transaction>> groupedTxs = {};
    for (final tx in filteredTxs) {
      final dateKey = DateFormat('yyyy-MM-dd').format(tx.timestamp);
      groupedTxs.putIfAbsent(dateKey, () => []).add(tx);
    }

    // 3. Build continuous day-by-day timeline starting from Today (index 0)
    // Strictly cap at Today — never allow navigating to tomorrow/future days
    final Set<String> dayKeySet = {};
    for (int i = 0; i < 60; i++) {
      dayKeySet.add(
        DateFormat('yyyy-MM-dd').format(todayDay.subtract(Duration(days: i))),
      );
    }
    for (final k in groupedTxs.keys) {
      final d = DateTime.parse(k);
      if (!d.isAfter(todayDay)) {
        dayKeySet.add(k);
      }
    }
    if (_pinnedSingleDateKey != null) {
      final d = DateTime.parse(_pinnedSingleDateKey!);
      if (!d.isAfter(todayDay)) {
        dayKeySet.add(_pinnedSingleDateKey!);
      }
    }
    final List<String> dayKeys = dayKeySet.toList()
      ..sort((a, b) => b.compareTo(a));

    final safeDayIndex = _currentDayIndex.clamp(0, dayKeys.length - 1);

    // Date-range filtered subset (when a manual date range is active)
    final List<Transaction> rangeTxs = _customDateRange == null
        ? const []
        : filteredTxs.where((tx) {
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
            return !tx.timestamp.isBefore(start) && !tx.timestamp.isAfter(end);
          }).toList();

    final List<Transaction> exportableTxs =
        _customDateRange != null ? rangeTxs : filteredTxs;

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
            if (_customDateRange == null && safeDayIndex != 0) ...[
              InkWell(
                onTap: () => _selectDay(0),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Today',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: emerald,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            _buildHeaderIconButton(
              icon: Icons.date_range_rounded,
              tooltip: 'Filter by Date or Range',
              isDark: isDark,
              cardColor: _customDateRange != null
                  ? emerald.withValues(alpha: 0.14)
                  : cardColor,
              borderColor: _customDateRange != null
                  ? emerald.withValues(alpha: 0.6)
                  : borderColor,
              iconColor: _customDateRange != null ? emerald : textPrimary,
              onTap: () => _showDateFilterSheet(dayKeys, isDark),
            ),
            const SizedBox(width: 8),
            _buildHeaderIconButton(
              icon: _isSearchExpanded
                  ? Icons.close_rounded
                  : Icons.search_rounded,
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
                exportableTxs,
                categories,
                accounts,
                baseCurrency,
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: ResponsiveCenter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact Top Controls (Search + Flow Filters + Day Strip)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isSearchExpanded) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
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
                              vertical: 11,
                            ),
                          ),
                          onChanged: (val) =>
                              setState(() => _searchQuery = val.trim()),
                        ),
                      ),
                    ],

                    // Compact Flow & Account Filter Strip
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildFilterPill(
                            label: 'All',
                            isSelected: _selectedFlow == 'ALL',
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            onTap: () => setState(() => _selectedFlow = 'ALL'),
                          ),
                          _buildFilterPill(
                            label: 'Income',
                            isSelected: _selectedFlow == 'INFLOW',
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            onTap: () =>
                                setState(() => _selectedFlow = 'INFLOW'),
                          ),
                          _buildFilterPill(
                            label: 'Expenses',
                            isSelected: _selectedFlow == 'OUTFLOW',
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            onTap: () =>
                                setState(() => _selectedFlow = 'OUTFLOW'),
                          ),
                          _buildFilterPill(
                            label: 'Transfers',
                            isSelected: _selectedFlow == 'TRANSFER',
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            onTap: () =>
                                setState(() => _selectedFlow = 'TRANSFER'),
                          ),
                          if (accounts.length >= 2)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () =>
                                    _showAccountFilterSheet(accounts, isDark),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedAccountId != null
                                        ? emerald.withValues(alpha: 0.14)
                                        : cardColor,
                                    borderRadius: BorderRadius.circular(10),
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
                                      const SizedBox(width: 3),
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
                    const SizedBox(height: 10),

                    // Active Date Range Banner OR Horizontal Day-by-Day Strip
                    if (_customDateRange != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: emerald.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.date_range_rounded,
                              size: 16,
                              color: emerald,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${DateFormat('dd MMM yyyy').format(_customDateRange!.start)} – ${DateFormat('dd MMM yyyy').format(_customDateRange!.end)}  •  ${rangeTxs.length} ${rangeTxs.length == 1 ? 'entry' : 'entries'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _customDateRange = null);
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      _buildDayStrip(
                        dayKeys: dayKeys,
                        groupedTxs: groupedTxs,
                        activeIndex: safeDayIndex,
                        todayDay: todayDay,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        emerald: emerald,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Main Expanded Area: Search OR Date Range OR Swipe Day-by-Day
              Expanded(
                child: _searchQuery.isNotEmpty
                    ? _buildSearchResultsList(
                        filteredTxs:
                            _customDateRange != null ? rangeTxs : filteredTxs,
                        categories: categories,
                        accounts: accounts,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        emerald: emerald,
                        bottomClearance: bottomClearance,
                      )
                    : (_customDateRange != null
                        ? _buildDateRangeList(
                            rangeTxs: rangeTxs,
                            todayDay: todayDay,
                            categories: categories,
                            accounts: accounts,
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            emerald: emerald,
                            bottomClearance: bottomClearance,
                          )
                        : PageView.builder(
                            controller: _dayPageController,
                            physics: const ClampingScrollPhysics(),
                            itemCount: dayKeys.length,
                            onPageChanged: (index) {
                              HapticFeedback.selectionClick();
                              setState(() => _currentDayIndex = index);
                              _scrollStripToIndex(index);
                            },
                            itemBuilder: (context, index) {
                              final dateKey = dayKeys[index];
                              final txsOnDate = groupedTxs[dateKey] ?? const [];
                              final parsedDate = DateTime.parse(dateKey);

                              return _buildDayPage(
                                parsedDate: parsedDate,
                                todayDay: todayDay,
                                txsOnDate: txsOnDate,
                                categories: categories,
                                accounts: accounts,
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                emerald: emerald,
                                bottomClearance: bottomClearance,
                              );
                            },
                          )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayPage({
    required DateTime parsedDate,
    required DateTime todayDay,
    required List<Transaction> txsOnDate,
    required List<AppCategory> categories,
    required List<Account> accounts,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required double bottomClearance,
  }) {
    final diffDays = todayDay.difference(parsedDate).inDays;
    final String dateTitle;
    if (diffDays == 0) {
      dateTitle = 'Today, ${DateFormat('dd MMM').format(parsedDate)}';
    } else if (diffDays == 1) {
      dateTitle = 'Yesterday, ${DateFormat('dd MMM').format(parsedDate)}';
    } else if (parsedDate.year == todayDay.year) {
      dateTitle = DateFormat('EEEE, dd MMM').format(parsedDate);
    } else {
      dateTitle = DateFormat('EEE, dd MMM yyyy').format(parsedDate);
    }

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

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: emerald,
      backgroundColor: cardColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(20, 2, 20, bottomClearance),
        children: [
          // Clean 1-line Day Header
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dateTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    color: textPrimary,
                  ),
                ),
                if (hasCashFlow)
                  CurrencyDisplay(
                    amount: dayNet,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: dayNet > 0 ? emerald : textMuted,
                    ),
                  )
                else if (txsOnDate.isNotEmpty)
                  Text(
                    '${txsOnDate.length} ${txsOnDate.length == 1 ? 'transfer' : 'transfers'}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textMuted,
                    ),
                  ),
              ],
            ),
          ),

          if (txsOnDate.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      size: 21,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No Transactions',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Swipe left or right to browse other days.',
                    style: TextStyle(fontSize: 12.5, color: textMuted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19),
                child: Column(
                  children: List.generate(txsOnDate.length, (index) {
                    final tx = txsOnDate[index];
                    final isLast = index == txsOnDate.length - 1;
                    return _buildResolvedRow(
                      tx: tx,
                      isLast: isLast,
                      showDateInSubtitle: false,
                      categories: categories,
                      accounts: accounts,
                      isDark: isDark,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    );
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDateRangeList({
    required List<Transaction> rangeTxs,
    required DateTime todayDay,
    required List<AppCategory> categories,
    required List<Account> accounts,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required double bottomClearance,
  }) {
    if (rangeTxs.isEmpty) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        color: emerald,
        backgroundColor: cardColor,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(20, 8, 20, bottomClearance),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(
                      Icons.date_range_rounded,
                      size: 21,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No Transactions in Range',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Try choosing a wider date range or clearing the filter.',
                    style: TextStyle(fontSize: 12.5, color: textMuted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final Map<String, List<Transaction>> grouped = {};
    for (final tx in rangeTxs) {
      final key = DateFormat('yyyy-MM-dd').format(tx.timestamp);
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: emerald,
      backgroundColor: cardColor,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(20, 2, 20, bottomClearance),
        itemCount: sortedKeys.length,
        itemBuilder: (context, idx) {
          final dateKey = sortedKeys[idx];
          final txsOnDate = grouped[dateKey]!;
          final parsedDate = DateTime.parse(dateKey);
          final diffDays = todayDay.difference(parsedDate).inDays;

          final String dateTitle;
          if (diffDays == 0) {
            dateTitle = 'Today, ${DateFormat('dd MMM').format(parsedDate)}';
          } else if (diffDays == 1) {
            dateTitle = 'Yesterday, ${DateFormat('dd MMM').format(parsedDate)}';
          } else if (parsedDate.year == todayDay.year) {
            dateTitle = DateFormat('EEE, dd MMM').format(parsedDate);
          } else {
            dateTitle = DateFormat('EEE, dd MMM yyyy').format(parsedDate);
          }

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
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        dateTitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      if (hasCashFlow)
                        CurrencyDisplay(
                          amount: dayNet,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: dayNet > 0 ? emerald : textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(19),
                    child: Column(
                      children: List.generate(txsOnDate.length, (i) {
                        return _buildResolvedRow(
                          tx: txsOnDate[i],
                          isLast: i == txsOnDate.length - 1,
                          showDateInSubtitle: false,
                          categories: categories,
                          accounts: accounts,
                          isDark: isDark,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textMuted: textMuted,
                          emerald: emerald,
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
    );
  }

  Widget _buildSearchResultsList({
    required List<Transaction> filteredTxs,
    required List<AppCategory> categories,
    required List<Account> accounts,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required double bottomClearance,
  }) {
    if (filteredTxs.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottomClearance),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Icon(Icons.search_off_rounded, size: 28, color: textMuted),
                const SizedBox(height: 10),
                Text(
                  'No matches for "$_searchQuery"',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 2, 20, bottomClearance),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Text(
            '${filteredTxs.length} matching ${filteredTxs.length == 1 ? 'result' : 'results'}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textMuted,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Column(
              children: List.generate(filteredTxs.length, (index) {
                final tx = filteredTxs[index];
                final isLast = index == filteredTxs.length - 1;
                return _buildResolvedRow(
                  tx: tx,
                  isLast: isLast,
                  showDateInSubtitle: true,
                  categories: categories,
                  accounts: accounts,
                  isDark: isDark,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  emerald: emerald,
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResolvedRow({
    required Transaction tx,
    required bool isLast,
    required bool showDateInSubtitle,
    required List<AppCategory> categories,
    required List<Account> accounts,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final cat = categories.firstWhere(
      (c) => c.id == tx.categoryId,
      orElse: () => AppCategory(
        id: '',
        name: tx.flowDirection == 'TRANSFER' ? 'Transfer' : 'General',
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
    final targetAcc = tx.transferTargetAccountId != null
        ? accounts.firstWhere(
            (a) => a.id == tx.transferTargetAccountId,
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
        _buildTransactionRow(
          tx: tx,
          cat: cat,
          acc: acc,
          targetAcc: targetAcc,
          showDateInSubtitle: showDateInSubtitle,
          isDark: isDark,
          borderColor: borderColor,
          textPrimary: textPrimary,
          textMuted: textMuted,
          emerald: emerald,
        ),
        if (!isLast)
          Padding(
            padding: const EdgeInsets.only(left: 68, right: 16),
            child: Container(height: 1, color: borderColor),
          ),
      ],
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
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : cardColor,
            borderRadius: BorderRadius.circular(10),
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

  Widget _buildDayStrip({
    required List<String> dayKeys,
    required Map<String, List<Transaction>> groupedTxs,
    required int activeIndex,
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
      height: 54,
      child: ListView.separated(
        controller: _dayStripScrollController,
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        itemCount: dayKeys.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final key = dayKeys[index];
          final date = DateTime.parse(key);
          final isSelected = activeIndex == index;
          final hasTxs = groupedTxs.containsKey(key);
          final diffDays = todayDay.difference(date).inDays;

          final String topLabel = diffDays == 0
              ? 'TODAY'
              : (diffDays == 1
                  ? 'YEST'
                  : DateFormat('EEE').format(date).toUpperCase());

          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _selectDay(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 48,
              padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
              decoration: BoxDecoration(
                color: isSelected ? activeBg : cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? activeBg : borderColor,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      topLabel,
                      style: TextStyle(
                        fontSize: 8.5,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: isSelected ? activeMuted : textMuted,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isSelected ? activeText : textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('MMM').format(date).toUpperCase(),
                          style: TextStyle(
                            fontSize: 8,
                            height: 1.05,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? activeMuted : textMuted,
                          ),
                        ),
                        if (hasTxs) ...[
                          const SizedBox(width: 2.5),
                          Container(
                            width: 3.5,
                            height: 3.5,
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
            ),
          );
        },
      ),
    );
  }

  Widget _buildTransactionRow({
    required Transaction tx,
    required AppCategory cat,
    required Account acc,
    required Account? targetAcc,
    required bool showDateInSubtitle,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final isCredit = tx.flowDirection == 'INFLOW';
    final isTransfer = tx.flowDirection == 'TRANSFER';

    final timePart = showDateInSubtitle
        ? DateFormat('dd MMM, HH:mm').format(tx.timestamp)
        : DateFormat('HH:mm').format(tx.timestamp);

    final subtitleText = isTransfer && targetAcc != null
        ? '${acc.name} → ${targetAcc.name} • $timePart'
        : '${acc.name} • $timePart';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          _showTransactionDetail(tx, cat, acc, targetAcc, isDark);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                        fontSize: 14.5,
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
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isCredit
                      ? emerald
                      : (isTransfer ? textPrimary : AppTheme.dangerRed),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
