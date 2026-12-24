import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/flow_segmented_control.dart';
import '../../../core/widgets/split_transaction_list.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../transaction_model.dart';
import '../transactions_provider.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/constants/currencies.dart';

class AddTransactionModal extends ConsumerStatefulWidget {
  final Transaction? existingTransaction;

  const AddTransactionModal({super.key, this.existingTransaction});

  @override
  ConsumerState<AddTransactionModal> createState() =>
      _AddTransactionModalState();
}

class _AddTransactionModalState extends ConsumerState<AddTransactionModal> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _flowDirection = 'EXPENSE';
  String? _selectedAccountId;
  String? _selectedCategoryId;
  String? _selectedTargetAccountId;
  bool _isSplitEnabled = false;
  bool _isTaxDeductible = false;
  bool _isSaving = false;
  DateTime _selectedTimestamp = DateTime.now();

  final List<TransactionSplitDraft> _splits = [];

  bool get _isEditing => widget.existingTransaction != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTransaction;
    if (existing != null) {
      _flowDirection = existing.flowDirection == 'TRANSFER'
          ? 'TRANSFER'
          : (existing.flowDirection == 'INFLOW' ? 'INCOME' : 'EXPENSE');
      _amountController.text =
          existing.amount.truncateToDouble() == existing.amount
              ? existing.amount.toStringAsFixed(0)
              : existing.amount.toStringAsFixed(2);
      _descriptionController.text = existing.description ?? '';
      _selectedAccountId = existing.accountId;
      _selectedTargetAccountId = existing.transferTargetAccountId;
      _selectedCategoryId = existing.categoryId;
      _isTaxDeductible = existing.isTaxDeductible;
      _selectedTimestamp = existing.timestamp;

      if (existing.splits.length > 1) {
        _isSplitEnabled = true;
        for (final s in existing.splits) {
          _splits.add(TransactionSplitDraft(
            amount: s.amount,
            categoryId: s.categoryId,
          ));
        }
      } else if (_selectedCategoryId == null && existing.splits.isNotEmpty) {
        _selectedCategoryId = existing.splits.first.categoryId;
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final accounts = ref.read(accountsProvider);
        if (accounts.isNotEmpty) {
          final defaultAcc = accounts.firstWhere(
            (a) => a.isDefault,
            orElse: () => accounts.first,
          );
          setState(() {
            _selectedAccountId = defaultAcc.id;
          });
        }
      });
    }
  }

  Future<void> _pickDate() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final initial = _selectedTimestamp.isAfter(now) ? now : _selectedTimestamp;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _selectedTimestamp = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedTimestamp.hour,
          _selectedTimestamp.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    HapticFeedback.selectionClick();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedTimestamp),
    );
    if (picked != null) {
      setState(() {
        _selectedTimestamp = DateTime(
          _selectedTimestamp.year,
          _selectedTimestamp.month,
          _selectedTimestamp.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onAddSplitItem(List<AppCategory> filteredCats) {
    if (filteredCats.isEmpty) return;
    setState(() {
      _splits.add(TransactionSplitDraft(
        amount: 0.0,
        categoryId: filteredCats.first.id,
      ));
    });
  }

  void _onDeleteSplitItem(int idx) {
    setState(() {
      _splits.removeAt(idx);
    });
  }

  void _showAccountPicker(
    BuildContext context,
    List<Account> accounts, {
    bool isTarget = false,
  }) {
    HapticFeedback.selectionClick();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final currentId = isTarget ? _selectedTargetAccountId : _selectedAccountId;

    final sorted = List<Account>.from(accounts)
      ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        maxHeightFactor: 0.65,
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
                    isTarget ? 'Select Destination Account' : 'Select Account',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppModalSheet.borderColor(isDark)),
            Flexible(
              child: Material(
                type: MaterialType.transparency,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: sorted.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final acc = sorted[index];
                    final isSelected = acc.id == currentId;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: isSelected
                          ? AppModalSheet.secondarySurfaceColor(isDark)
                          : null,
                      leading: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: acc.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(
                        acc.name,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        acc.type.toUpperCase(),
                        style: TextStyle(fontSize: 10.5, color: textMuted),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_rounded, size: 18, color: emerald)
                          : null,
                      onTap: () {
                        HapticFeedback.selectionClick();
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
          ],
        ),
      ),
    );
  }

  void _showCategoryPicker(
    BuildContext context,
    List<AppCategory> categories,
  ) {
    HapticFeedback.selectionClick();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        maxHeightFactor: 0.65,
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
                    'Select ${_flowDirection == 'INCOME' ? 'Income' : 'Expense'} Category',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppModalSheet.borderColor(isDark)),
            Flexible(
              child: Material(
                type: MaterialType.transparency,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    final isSelected = cat.id == _selectedCategoryId;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: isSelected
                          ? AppModalSheet.secondarySurfaceColor(isDark)
                          : null,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppModalSheet.secondarySurfaceColor(isDark),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppModalSheet.borderColor(isDark),
                          ),
                        ),
                        child: Icon(cat.icon, size: 18, color: textPrimary),
                      ),
                      title: Text(
                        cat.name,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_rounded, size: 18, color: emerald)
                          : null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedCategoryId = cat.id);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveTransaction() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    final cleanedAmount =
        _amountController.text.replaceAll(',', '').trim();
    final amount = double.tryParse(cleanedAmount) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount greater than zero.'),
        ),
      );
      return;
    }

    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account.')),
      );
      return;
    }

    if (_flowDirection == 'TRANSFER') {
      if (_selectedTargetAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select a target destination account.'),
          ),
        );
        return;
      }
      if (_selectedAccountId == _selectedTargetAccountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Source and Destination accounts must be different.'),
          ),
        );
        return;
      }
    } else {
      if (!_isSplitEnabled && _selectedCategoryId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a category.')),
        );
        return;
      }

      if (_isSplitEnabled) {
        if (_splits.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please add at least one split item.')),
          );
          return;
        }

        final totalSplit =
            _splits.fold<double>(0.0, (sum, item) => sum + item.amount);
        if ((totalSplit - amount).abs() > 0.01) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Split amounts sum ($totalSplit) must match total amount ($amount).',
              ),
            ),
          );
          return;
        }
      }
    }

    HapticFeedback.mediumImpact();

    final flow = _flowDirection == 'TRANSFER'
        ? 'TRANSFER'
        : (_flowDirection == 'INCOME' ? 'INFLOW' : 'OUTFLOW');

    final List<TransactionSplit> finalSplits = [];
    if (_flowDirection != 'TRANSFER') {
      if (_isSplitEnabled) {
        for (final s in _splits) {
          finalSplits.add(TransactionSplit(
            id: DateTime.now().millisecondsSinceEpoch.toString() +
                s.hashCode.toString(),
            transactionId: '',
            categoryId: s.categoryId,
            amount: s.amount,
            flowDirection: flow,
            description: _descriptionController.text.trim().isNotEmpty
                ? _descriptionController.text.trim()
                : null,
          ));
        }
      } else {
        finalSplits.add(TransactionSplit(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          transactionId: '',
          categoryId: _selectedCategoryId!,
          amount: amount,
          flowDirection: flow,
          description: _descriptionController.text.trim().isNotEmpty
              ? _descriptionController.text.trim()
              : null,
        ));
      }
    }

    final txType = _flowDirection == 'TRANSFER'
        ? 'TRANSFER'
        : (_flowDirection == 'INCOME' ? 'INCOME' : 'EXPENSE');
    final desc = _descriptionController.text.trim().isNotEmpty
        ? _descriptionController.text.trim()
        : null;

    setState(() => _isSaving = true);
    try {
      if (_isEditing) {
        await ref.read(transactionsProvider.notifier).updateTransaction(
              id: widget.existingTransaction!.id,
              flowDirection: flow,
              transactionType: txType,
              amount: amount,
              categoryId: _flowDirection == 'TRANSFER'
                  ? null
                  : (_isSplitEnabled ? null : _selectedCategoryId),
              accountId: _selectedAccountId!,
              transferTargetAccountId:
                  _flowDirection == 'TRANSFER' ? _selectedTargetAccountId : null,
              baseCurrencyAmount: amount,
              exchangeRate: 1.0,
              timestamp: _selectedTimestamp,
              description: desc,
              isTaxDeductible:
                  _flowDirection == 'EXPENSE' ? _isTaxDeductible : false,
              splits: finalSplits,
            );
      } else {
        await ref.read(transactionsProvider.notifier).addTransaction(
              flowDirection: flow,
              transactionType: txType,
              amount: amount,
              categoryId: _flowDirection == 'TRANSFER'
                  ? null
                  : (_isSplitEnabled ? null : _selectedCategoryId),
              accountId: _selectedAccountId!,
              transferTargetAccountId:
                  _flowDirection == 'TRANSFER' ? _selectedTargetAccountId : null,
              baseCurrencyAmount: amount,
              exchangeRate: 1.0,
              timestamp: _selectedTimestamp,
              description: desc,
              isTaxDeductible:
                  _flowDirection == 'EXPENSE' ? _isTaxDeductible : false,
              splits: finalSplits,
            );
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing ? 'Transaction updated.' : 'Transaction recorded.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save transaction: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    final symbol = worldCurrencies[baseCurrency] ?? '\$';

    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
    final borderColor = AppModalSheet.borderColor(isDark);

    final filteredCategories =
        categories.where((cat) => cat.categoryType == _flowDirection).toList();
    final sortedCategories = List<AppCategory>.from(filteredCategories)
      ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    if (_flowDirection != 'TRANSFER' && sortedCategories.isNotEmpty) {
      if (_selectedCategoryId == null ||
          !sortedCategories.any((c) => c.id == _selectedCategoryId)) {
        final defaultCat = sortedCategories.firstWhere(
          (c) => c.isDefault,
          orElse: () => sortedCategories.first,
        );
        _selectedCategoryId = defaultCat.id;
      }
    }

    if (accounts.isNotEmpty) {
      if (_selectedAccountId == null ||
          !accounts.any((a) => a.id == _selectedAccountId)) {
        final defaultAcc = accounts.firstWhere(
          (a) => a.isDefault,
          orElse: () => accounts.first,
        );
        _selectedAccountId = defaultAcc.id;
      }
    }

    if (_flowDirection == 'TRANSFER' && accounts.length >= 2) {
      if (_selectedTargetAccountId == null ||
          _selectedTargetAccountId == _selectedAccountId ||
          !accounts.any((a) => a.id == _selectedTargetAccountId)) {
        _selectedTargetAccountId = accounts
            .firstWhere(
              (a) => a.id != _selectedAccountId,
              orElse: () => accounts.last,
            )
            .id;
      }
    }

    final activeAccount = accounts.isNotEmpty
        ? accounts.firstWhere(
            (a) => a.id == _selectedAccountId,
            orElse: () => accounts.first,
          )
        : null;
    final targetAccount =
        (_selectedTargetAccountId != null && accounts.isNotEmpty)
            ? accounts.firstWhere(
                (a) => a.id == _selectedTargetAccountId,
                orElse: () => accounts.last,
              )
            : null;
    final activeCategory = sortedCategories.isNotEmpty
        ? sortedCategories.firstWhere(
            (c) => c.id == _selectedCategoryId,
            orElse: () => sortedCategories.first,
          )
        : null;

    final activeAccent =
        _flowDirection == 'EXPENSE' ? AppTheme.dangerRed : emerald;

    return AppModalSheet(
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean Modal Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Transaction' : 'Record Transaction',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: textPrimary,
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: secondarySurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Unified 3-Tab Flow Switcher
              FlowSegmentedControl(
                selectedValue: _flowDirection,
                onValueChanged: (val) {
                  setState(() {
                    _flowDirection = val;
                    _selectedCategoryId = null;
                    _isSplitEnabled = false;
                    _splits.clear();
                  });
                },
              ),
              const SizedBox(height: 16),

              // Clean Neo-Minimalist Amount Input Container
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: secondarySurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AMOUNT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: textPrimary,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: '0.00',
                        hintStyle: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: textMuted.withValues(alpha: 0.45),
                        ),
                        prefixText: '$symbol ',
                        prefixStyle: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: activeAccent,
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Enter amount';
                        }
                        final numVal = double.tryParse(val.trim());
                        if (numVal == null || numVal <= 0) {
                          return 'Invalid amount';
                        }
                        return null;
                      },
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Account / Transfer / Category Selector Cards
              if (_flowDirection == 'TRANSFER') ...[
                Row(
                  children: [
                    Expanded(
                      child: _buildSelectorTile(
                        label: 'FROM',
                        value: activeAccount?.name ?? 'Select account',
                        dotColor: activeAccount?.color,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        onTap: accounts.isEmpty
                            ? null
                            : () => _showAccountPicker(
                                  context,
                                  accounts,
                                  isTarget: false,
                                ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: InkWell(
                        onTap: accounts.length < 2
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  final tmp = _selectedAccountId;
                                  _selectedAccountId = _selectedTargetAccountId;
                                  _selectedTargetAccountId = tmp;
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
                            color: emerald,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _buildSelectorTile(
                        label: 'TO',
                        value: targetAccount?.name ?? 'Select account',
                        dotColor: targetAccount?.color,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        onTap: accounts.length < 2
                            ? null
                            : () => _showAccountPicker(
                                  context,
                                  accounts,
                                  isTarget: true,
                                ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: _buildSelectorTile(
                        label: 'ACCOUNT',
                        value: activeAccount?.name ?? 'Select account',
                        dotColor: activeAccount?.color,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        onTap: accounts.isEmpty
                            ? null
                            : () => _showAccountPicker(
                                  context,
                                  accounts,
                                  isTarget: false,
                                ),
                      ),
                    ),
                    if (!_isSplitEnabled) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildSelectorTile(
                          label: 'CATEGORY',
                          value: activeCategory?.name ?? 'Select category',
                          icon: activeCategory?.icon,
                          secondarySurface: secondarySurface,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textMuted: textMuted,
                          onTap: sortedCategories.isEmpty
                              ? null
                              : () => _showCategoryPicker(
                                    context,
                                    sortedCategories,
                                  ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 12),

              // Date & Time Selector Row
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _buildSelectorTile(
                      label: 'DATE',
                      value: DateFormat('dd MMM yyyy').format(_selectedTimestamp),
                      icon: Icons.calendar_today_rounded,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      showChevron: false,
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _buildSelectorTile(
                      label: 'TIME',
                      value: DateFormat('HH:mm').format(_selectedTimestamp),
                      icon: Icons.access_time_rounded,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      showChevron: false,
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Memo / Notes Input
              TextFormField(
                controller: _descriptionController,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
                decoration: InputDecoration(
                  labelText: 'Memo / Note',
                  hintText: 'Optional note or reference',
                  filled: true,
                  fillColor: secondarySurface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: emerald, width: 1.4),
                  ),
                ),
              ),

              if (_flowDirection != 'TRANSFER') ...[
                const SizedBox(height: 12),
                // Compact Split & Tax Toggles Container
                Container(
                  decoration: BoxDecoration(
                    color: secondarySurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Split across categories',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: textPrimary,
                              ),
                            ),
                            Switch.adaptive(
                              value: _isSplitEnabled,
                              activeTrackColor: emerald,
                              onChanged: (val) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _isSplitEnabled = val;
                                  if (val) {
                                    _splits.clear();
                                    _onAddSplitItem(filteredCategories);
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      if (_flowDirection == 'EXPENSE') ...[
                        Container(height: 1, color: borderColor),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Tax deductible expense',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: textPrimary,
                                ),
                              ),
                              Switch.adaptive(
                                value: _isTaxDeductible,
                                activeTrackColor: emerald,
                                onChanged: (val) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _isTaxDeductible = val);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_isSplitEnabled) ...[
                  const SizedBox(height: 12),
                  SplitTransactionList(
                    totalAmount:
                        double.tryParse(_amountController.text.trim()) ?? 0.0,
                    flowDirection: _flowDirection,
                    categories: filteredCategories,
                    splits: _splits,
                    onAddSplit: () => _onAddSplitItem(filteredCategories),
                    onDeleteSplit: _onDeleteSplitItem,
                    onSplitsChanged: () => setState(() {}),
                    currencySymbol: symbol,
                  ),
                ],
              ],

              const SizedBox(height: 20),
              // Bottom Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: borderColor),
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveTransaction,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: activeAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isEditing
                                  ? 'Update Transaction'
                                  : 'Save Transaction',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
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

  Widget _buildSelectorTile({
    required String label,
    required String value,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    Color? dotColor,
    IconData? icon,
    bool showChevron = true,
    VoidCallback? onTap,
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
                letterSpacing: 0.7,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                ] else if (icon != null) ...[
                  Icon(icon, size: 15, color: textMuted),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showChevron)
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: textMuted,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
