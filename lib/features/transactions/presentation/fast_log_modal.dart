import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/constants/currencies.dart';
import '../../../core/services/preference_service.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../transactions_provider.dart';

class FastLogModal extends ConsumerStatefulWidget {
  final String initialFlow; // 'OUTFLOW', 'INFLOW', or 'TRANSFER'
  const FastLogModal({super.key, this.initialFlow = 'OUTFLOW'});

  @override
  ConsumerState<FastLogModal> createState() => _FastLogModalState();
}

class _FastLogModalState extends ConsumerState<FastLogModal> {
  String _amountStr = '0';
  late String _flowDirection;
  String? _selectedAccountId;
  String? _selectedTargetAccountId;
  String? _selectedCategoryId;
  String _note = '';
  bool _isTaxDeductible = false;
  bool _showNotesField = false;

  @override
  void initState() {
    super.initState();
    _flowDirection = widget.initialFlow;
  }

  void _onKeypadTap(String value) {
    HapticFeedback.lightImpact();
    setState(() {
      if (value == 'C') {
        _amountStr = '0';
        return;
      }
      if (value == '<') {
        if (_amountStr.length > 1) {
          _amountStr = _amountStr.substring(0, _amountStr.length - 1);
        } else {
          _amountStr = '0';
        }
        return;
      }
      if (value == '.') {
        if (!_amountStr.contains('.')) {
          _amountStr += '.';
        }
        return;
      }

      // If amount is '0', replace it unless '.'
      if (_amountStr == '0') {
        _amountStr = value;
      } else {
        // limit decimals to 2 places
        if (_amountStr.contains('.')) {
          final parts = _amountStr.split('.');
          if (parts.length > 1 && parts[1].length >= 2) {
            return;
          }
        }
        if (_amountStr.length < 10) {
          _amountStr += value;
        }
      }
    });
  }

  void _addQuickAmount(double delta) {
    HapticFeedback.mediumImpact();
    final current = double.tryParse(_amountStr) ?? 0.0;
    final updated = current + delta;
    setState(() {
      _amountStr = updated.toStringAsFixed(updated.truncateToDouble() == updated ? 0 : 2);
    });
  }

  Future<void> _submitTransaction(
    AppCategory category,
    Account account, {
    Account? targetAccount,
  }) async {
    final amount = double.tryParse(_amountStr) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount greater than 0'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final isTransfer = _flowDirection == 'TRANSFER';
    if (isTransfer) {
      if (targetAccount == null ||
          targetAccount.id.isEmpty ||
          targetAccount.id == account.id) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select two different accounts to transfer funds'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    HapticFeedback.heavyImpact();

    await ref.read(transactionsProvider.notifier).addTransaction(
      amount: amount,
      timestamp: DateTime.now(),
      accountId: account.id,
      categoryId: isTransfer ? null : category.id,
      transferTargetAccountId: isTransfer ? targetAccount!.id : null,
      description: _note.isNotEmpty
          ? _note
          : (isTransfer ? 'Account Transfer' : category.name),
      isTaxDeductible: isTransfer ? false : _isTaxDeductible,
      flowDirection: _flowDirection,
      transactionType: isTransfer
          ? 'TRANSFER'
          : (_flowDirection == 'INFLOW' ? 'INCOME' : 'EXPENSE'),
      baseCurrencyAmount: amount,
      exchangeRate: 1.0,
    );

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: AppTheme.darkSurface,
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppTheme.emeraldGreen, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isTransfer
                      ? 'Transferred $amount from ${account.name} to ${targetAccount!.name}'
                      : 'Logged ${_flowDirection == 'INFLOW' ? '+$amount' : '-$amount'} to ${category.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final symbol = worldCurrencies[baseCurrency] ?? '\$';
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);

    final targetCategoryType = _flowDirection == 'INFLOW' ? 'INCOME' : 'EXPENSE';
    final filteredCategories = categories.where((c) => c.categoryType == targetCategoryType).toList();
    final sortedCategories = List<AppCategory>.from(filteredCategories)
      ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    if (_selectedCategoryId == null || !sortedCategories.any((c) => c.id == _selectedCategoryId)) {
      if (sortedCategories.isNotEmpty) {
        final defaultCat = sortedCategories.firstWhere((c) => c.isDefault, orElse: () => sortedCategories.first);
        _selectedCategoryId = defaultCat.id;
      }
    }

    if (_selectedAccountId == null || !accounts.any((a) => a.id == _selectedAccountId)) {
      if (accounts.isNotEmpty) {
        final defaultAcc = accounts.firstWhere((a) => a.isDefault, orElse: () => accounts.first);
        _selectedAccountId = defaultAcc.id;
      }
    }

    if (accounts.length >= 2) {
      if (_selectedTargetAccountId == null ||
          _selectedTargetAccountId == _selectedAccountId ||
          !accounts.any((a) => a.id == _selectedTargetAccountId)) {
        final otherAcc = accounts.firstWhere(
          (a) => a.id != _selectedAccountId,
          orElse: () => accounts.last,
        );
        _selectedTargetAccountId = otherAcc.id;
      }
    } else {
      _selectedTargetAccountId = null;
    }

    final activeAccount = accounts.firstWhere(
      (a) => a.id == _selectedAccountId,
      orElse: () => accounts.isNotEmpty
          ? accounts.first
          : Account(id: '', name: 'Default Wallet', balance: 0.0, type: 'cash', color: Colors.grey),
    );

    final targetAccount = _selectedTargetAccountId != null
        ? accounts.firstWhere(
            (a) => a.id == _selectedTargetAccountId,
            orElse: () => activeAccount,
          )
        : null;

    final activeCategory = sortedCategories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => sortedCategories.isNotEmpty
          ? sortedCategories.first
          : AppCategory(
              id: '',
              name: _flowDirection == 'INFLOW' ? 'Salary / Wage' : 'Food & Dining',
              icon: Icons.payments_rounded,
              spent: 0,
              budget: 0,
              color: AppTheme.emeraldGreen,
              categoryType: targetCategoryType,
            ),
    );

    final isExpense = _flowDirection == 'OUTFLOW';
    final isTransfer = _flowDirection == 'TRANSFER';
    final emeraldAccent = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final primaryColor = isExpense ? AppTheme.dangerRed : emeraldAccent;
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
    final borderColor = AppModalSheet.borderColor(isDark);
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    return AppModalSheet(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full-width 3-Tab Segmented Flow Toggle (Expense / Income / Transfer)
            Container(
              decoration: BoxDecoration(
                color: secondarySurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              padding: const EdgeInsets.all(3),
              child: Row(
                children: [
                  Expanded(
                    child: _buildFlowPill('Expense', 'OUTFLOW', AppTheme.dangerRed),
                  ),
                  Expanded(
                    child: _buildFlowPill('Income', 'INFLOW', emeraldAccent),
                  ),
                  Expanded(
                    child: _buildFlowPill('Transfer', 'TRANSFER', emeraldAccent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Hero Display: Big Amount
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    symbol,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _amountStr,
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      color: textPrimary,
                      letterSpacing: -1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Quick Increment Chips
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildIncrementChip('+10', 10),
                const SizedBox(width: 8),
                _buildIncrementChip('+50', 50),
                const SizedBox(width: 8),
                _buildIncrementChip('+100', 100),
                const SizedBox(width: 8),
                _buildIncrementChip('+500', 500),
              ],
            ),
            const SizedBox(height: 16),

            if (isTransfer) ...[
              // Transfer From -> To Account Selector Row
              if (accounts.length < 2)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: secondarySurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 18, color: textMuted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Add at least 2 accounts to transfer funds between them.',
                          style: TextStyle(fontSize: 12, color: textMuted, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _buildTransferAccountCard(
                        label: 'FROM',
                        account: activeAccount,
                        isDark: isDark,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        onTap: () => _showAccountSelectMenu(context, accounts, isTarget: false),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            final temp = _selectedAccountId;
                            _selectedAccountId = _selectedTargetAccountId;
                            _selectedTargetAccountId = temp;
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: secondarySurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            size: 18,
                            color: emeraldAccent,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _buildTransferAccountCard(
                        label: 'TO',
                        account: targetAccount ?? activeAccount,
                        isDark: isDark,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        onTap: () => _showAccountSelectMenu(context, accounts, isTarget: true),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 14),
            ] else ...[
              // Account & Category Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Account Selector Chip
                  InkWell(
                    onTap: () => _showAccountSelectMenu(context, accounts, isTarget: false),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: secondarySurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: activeAccount.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 130),
                            child: Text(
                              activeAccount.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: textMuted),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _showCategorySelectMenu(context, sortedCategories),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'All Categories (${sortedCategories.length})',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: emeraldAccent,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 14,
                            color: emeraldAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Sleek Horizontal Category Carousel
              SizedBox(
                height: 44,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: sortedCategories.length,
                  itemBuilder: (context, idx) {
                    final cat = sortedCategories[idx];
                    final isSelected = _selectedCategoryId == cat.id;

                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedCategoryId = cat.id;
                          });
                        },
                        onDoubleTap: () {
                          setState(() {
                            _selectedCategoryId = cat.id;
                          });
                          _submitTransaction(cat, activeAccount);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? cat.color.withValues(alpha: 0.16)
                                : secondarySurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? cat.color : borderColor,
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: cat.color.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(cat.icon, color: cat.color, size: 14),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                cat.name,
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                  fontSize: 11.5,
                                  color: isSelected ? textPrimary : textMuted,
                                ),
                              ),
                              if (cat.isDefault) ...[
                                const SizedBox(width: 5),
                                const Icon(Icons.star_rounded, size: 12, color: AppTheme.goldAccent),
                              ],
                              if (cat.isSystem) ...[
                                const SizedBox(width: 5),
                                const Icon(Icons.lock_outline_rounded, size: 11, color: Colors.blueGrey),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Optional Note & Tax Tag
            if (_showNotesField) ...[
              TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: isTransfer ? 'Transfer reference note...' : 'Memo / Reference note...',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  suffixIcon: isTransfer
                      ? null
                      : IconButton(
                          icon: Icon(
                            _isTaxDeductible ? Icons.receipt_long_rounded : Icons.receipt_long_outlined,
                            color: _isTaxDeductible ? emeraldAccent : Colors.grey,
                          ),
                          tooltip: 'Tax Deductible',
                          onPressed: () {
                            setState(() => _isTaxDeductible = !_isTaxDeductible);
                          },
                        ),
                ),
                onChanged: (v) => _note = v,
              ),
              const SizedBox(height: 10),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _showNotesField = true),
                    child: Row(
                      children: [
                        Icon(Icons.edit_note_rounded, size: 16, color: textMuted),
                        const SizedBox(width: 6),
                        Text(
                          _note.isEmpty ? 'Add Memo / Note' : 'Memo: $_note',
                          style: TextStyle(fontSize: 11.5, color: textMuted, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  if (!isTransfer)
                    GestureDetector(
                      onTap: () => setState(() => _isTaxDeductible = !_isTaxDeductible),
                      child: Row(
                        children: [
                          Icon(
                            _isTaxDeductible ? Icons.check_circle_rounded : Icons.circle_outlined,
                            size: 14,
                            color: _isTaxDeductible ? emeraldAccent : textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Tax Deductible',
                            style: TextStyle(fontSize: 11.5, color: textMuted, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            // Custom Tactical Keypad
            _buildNumpadGrid(isDark),
            const SizedBox(height: 12),

            // Prominent Action Button
            ElevatedButton.icon(
              onPressed: (isTransfer && accounts.length < 2)
                  ? null
                  : () => _submitTransaction(
                        activeCategory,
                        activeAccount,
                        targetAccount: targetAccount,
                      ),
              icon: Icon(
                isTransfer ? Icons.swap_horiz_rounded : Icons.check_circle_rounded,
                size: 20,
              ),
              label: Text(
                isTransfer
                    ? 'Transfer Funds • $symbol$_amountStr'
                    : 'Record ${isExpense ? 'Expense' : 'Income'} • $symbol$_amountStr',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  letterSpacing: 0.2,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransferAccountCard({
    required String label,
    required Account account,
    required bool isDark,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: secondarySurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: account.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    account.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: textMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlowPill(String label, String value, Color color) {
    final isSelected = _flowDirection == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _flowDirection = value;
          _selectedCategoryId = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildIncrementChip(String label, double amount) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () => _addQuickAmount(amount),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppModalSheet.secondarySurfaceColor(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppModalSheet.borderColor(isDark)),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5),
        ),
      ),
    );
  }

  Widget _buildNumpadGrid(bool isDark) {
    final keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['.', '0', '<'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6.0),
          child: Row(
            children: row.map((key) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3.0),
                  child: InkWell(
                    onTap: () => _onKeypadTap(key),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppModalSheet.secondarySurfaceColor(isDark),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppModalSheet.borderColor(isDark)),
                      ),
                      alignment: Alignment.center,
                      child: key == '<'
                          ? const Icon(Icons.backspace_outlined, size: 18)
                          : Text(
                              key,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  void _showAccountSelectMenu(
    BuildContext context,
    List<Account> accounts, {
    bool isTarget = false,
  }) {
    final sortedAccounts = List<Account>.from(accounts)
      ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentSelectedId = isTarget ? _selectedTargetAccountId : _selectedAccountId;

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return AppModalSheet(
          maxHeightFactor: 0.68,
          includeKeyboardInset: false,
          padding: EdgeInsets.fromLTRB(
            0,
            12,
            0,
            MediaQuery.viewPaddingOf(ctx).bottom + 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isTarget ? 'Select Destination Account' : 'Select Source Account',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: Material(
                  type: MaterialType.transparency,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: sortedAccounts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final acc = sortedAccounts[index];
                      final isSelected = acc.id == currentSelectedId;
                      return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      tileColor: isSelected ? AppModalSheet.secondarySurfaceColor(isDark) : null,
                      leading: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(color: acc.color, shape: BoxShape.circle),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              acc.name,
                              style: TextStyle(
                                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (acc.isDefault) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.goldAccent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.star_rounded, size: 11, color: AppTheme.goldAccent),
                                  SizedBox(width: 2),
                                  Text(
                                    'DEFAULT',
                                    style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppTheme.goldAccent),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(acc.type.toUpperCase(), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            acc.balance.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          if (isSelected) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.check_rounded, size: 18, color: AppTheme.emeraldGreen),
                          ],
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          if (isTarget) {
                            if (acc.id == _selectedAccountId) {
                              _selectedAccountId = _selectedTargetAccountId;
                            }
                            _selectedTargetAccountId = acc.id;
                          } else {
                            if (acc.id == _selectedTargetAccountId) {
                              _selectedTargetAccountId = _selectedAccountId;
                            }
                            _selectedAccountId = acc.id;
                          }
                        });
                        Navigator.pop(ctx);
                      },
                    );
                  },
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showCategorySelectMenu(BuildContext context, List<AppCategory> categories) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return AppModalSheet(
          maxHeightFactor: 0.68,
          includeKeyboardInset: false,
          padding: EdgeInsets.fromLTRB(
            0,
            12,
            0,
            MediaQuery.viewPaddingOf(ctx).bottom + 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select ${_flowDirection == 'INFLOW' ? 'Income' : 'Expense'} Category',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: Material(
                  type: MaterialType.transparency,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final isSelected = cat.id == _selectedCategoryId;
                      return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      tileColor: isSelected ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)) : null,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: cat.color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(cat.icon, color: cat.color, size: 20),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              cat.name,
                              style: TextStyle(
                                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (cat.isDefault) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.goldAccent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.star_rounded, size: 11, color: AppTheme.goldAccent),
                                  SizedBox(width: 2),
                                  Text(
                                    'DEFAULT',
                                    style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppTheme.goldAccent),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (cat.isSystem) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blueGrey.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'SYSTEM',
                                style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.blueGrey),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        cat.categoryType == 'EXPENSE'
                            ? (cat.isEssential ? 'Mandatory Need' : 'Discretionary Want')
                            : 'Income Stream',
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle_rounded, size: 20, color: AppTheme.emeraldGreen)
                          : null,
                      onTap: () {
                        setState(() => _selectedCategoryId = cat.id);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}
