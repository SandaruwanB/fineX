import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/currencies.dart';
import '../../../core/services/preference_service.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../transactions_provider.dart';

class FastLogModal extends ConsumerStatefulWidget {
  final String initialFlow; // 'OUTFLOW' or 'INFLOW'
  const FastLogModal({super.key, this.initialFlow = 'OUTFLOW'});

  @override
  ConsumerState<FastLogModal> createState() => _FastLogModalState();
}

class _FastLogModalState extends ConsumerState<FastLogModal> {
  String _amountStr = '0';
  late String _flowDirection;
  String? _selectedAccountId;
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

  Future<void> _submitTransaction(AppCategory category, Account account) async {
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

    HapticFeedback.heavyImpact();

    await ref.read(transactionsProvider.notifier).addTransaction(
      amount: amount,
      timestamp: DateTime.now(),
      accountId: account.id,
      categoryId: category.id,
      description: _note.isNotEmpty ? _note : category.name,
      isTaxDeductible: _isTaxDeductible,
      flowDirection: _flowDirection,
      transactionType: _flowDirection == 'INFLOW' ? 'INCOME' : 'EXPENSE',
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
              Text(
                'Logged ${_flowDirection == 'INFLOW' ? '+$amount' : '-$amount'} to ${category.name}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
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

    final activeAccount = accounts.firstWhere(
      (a) => a.id == _selectedAccountId,
      orElse: () => accounts.isNotEmpty
          ? accounts.first
          : Account(id: '', name: 'Default Wallet', balance: 0.0, type: 'cash', color: Colors.grey),
    );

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
    final primaryColor = isExpense ? AppTheme.dangerRed : AppTheme.emeraldGreen;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0D131F) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Header Row: Segmented Flow Toggle & Account Picker Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Flow Toggle
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    children: [
                      _buildFlowPill('Expense', 'OUTFLOW', AppTheme.dangerRed),
                      _buildFlowPill('Income', 'INFLOW', AppTheme.emeraldGreen),
                    ],
                  ),
                ),

                // Account Selector Chip
                InkWell(
                  onTap: () => _showAccountSelectMenu(context, accounts),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: activeAccount.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          activeAccount.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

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
                      color: isDark ? Colors.white : Colors.black87,
                      letterSpacing: -1.0,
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
            const SizedBox(height: 14),

            // Category Selection Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'CATEGORY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isExpense)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: activeCategory.isEssential
                              ? AppTheme.emeraldGreen.withValues(alpha: 0.12)
                              : AppTheme.purpleAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          activeCategory.isEssential ? 'MANDATORY (NEED)' : 'OPTIONAL (WANT)',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                            color: activeCategory.isEssential ? AppTheme.emeraldGreen : AppTheme.purpleAccent,
                          ),
                        ),
                      ),
                  ],
                ),
                InkWell(
                  onTap: () => _showCategorySelectMenu(context, sortedCategories),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View All (${sortedCategories.length})',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isDark ? AppTheme.neonBlue : const Color(0xFF0284C7),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: isDark ? AppTheme.neonBlue : const Color(0xFF0284C7),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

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
                              ? cat.color.withValues(alpha: 0.2)
                              : (isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? cat.color
                                : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
                            width: isSelected ? 2.0 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: cat.color.withValues(alpha: 0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  )
                                ]
                              : null,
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
                                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                                fontSize: 11.5,
                                color: isSelected
                                    ? (isDark ? Colors.white : Colors.black87)
                                    : (isDark ? Colors.grey[300] : Colors.grey[700]),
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

            // Optional Note & Tax Tag
            if (_showNotesField) ...[
              TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Memo / Reference note...',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          _isTaxDeductible ? Icons.receipt_long_rounded : Icons.receipt_long_outlined,
                          color: _isTaxDeductible ? AppTheme.emeraldGreen : Colors.grey,
                        ),
                        tooltip: 'Tax Deductible',
                        onPressed: () {
                          setState(() => _isTaxDeductible = !_isTaxDeductible);
                        },
                      ),
                    ],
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
                        const Icon(Icons.edit_note_rounded, size: 16, color: Colors.grey),
                        const SizedBox(width: 6),
                        Text(
                          _note.isEmpty ? 'Add Memo / Note' : 'Memo: $_note',
                          style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _isTaxDeductible = !_isTaxDeductible),
                    child: Row(
                      children: [
                        Icon(
                          _isTaxDeductible ? Icons.check_circle_rounded : Icons.circle_outlined,
                          size: 14,
                          color: _isTaxDeductible ? AppTheme.emeraldGreen : Colors.grey,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Tax Deductible',
                          style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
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

            // Prominent Action Button: Record Transaction
            ElevatedButton.icon(
              onPressed: () => _submitTransaction(activeCategory, activeAccount),
              icon: const Icon(Icons.check_circle_rounded, size: 20),
              label: Text(
                'Record ${isExpense ? 'Expense' : 'Income'} • $symbol$_amountStr',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  letterSpacing: 0.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 4,
                shadowColor: primaryColor.withValues(alpha: 0.4),
              ),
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey,
            fontWeight: FontWeight.w800,
            fontSize: 11,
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
          color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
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
          padding: const EdgeInsets.only(bottom: 5.0),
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
                        color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                        ),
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

  void _showAccountSelectMenu(BuildContext context, List<Account> accounts) {
    final sortedAccounts = List<Account>.from(accounts)
      ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      isDismissible: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(ctx).bottom),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF101726) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Select Source Account',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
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
                      final isSelected = acc.id == _selectedAccountId;
                      return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      tileColor: isSelected ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)) : null,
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
                        setState(() => _selectedAccountId = acc.id);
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

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      isDismissible: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(ctx).bottom),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF101726) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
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
