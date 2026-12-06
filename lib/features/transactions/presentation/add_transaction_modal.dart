import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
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
  ConsumerState<AddTransactionModal> createState() => _AddTransactionModalState();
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
      _amountController.text = existing.amount.truncateToDouble() == existing.amount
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
          final defaultAcc = accounts.firstWhere((a) => a.isDefault, orElse: () => accounts.first);
          setState(() {
            _selectedAccountId = defaultAcc.id;
          });
        }
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedTimestamp,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount greater than zero.')),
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
          const SnackBar(content: Text('Please select a target destination account.')),
        );
        return;
      }
      if (_selectedAccountId == _selectedTargetAccountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Source and Destination accounts must be different.')),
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

        final totalSplit = _splits.fold<double>(0.0, (sum, item) => sum + item.amount);
        if ((totalSplit - amount).abs() > 0.01) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Split amounts sum ($totalSplit) must match total amount ($amount).')),
          );
          return;
        }
      }
    }

    final flow = _flowDirection == 'TRANSFER'
        ? 'TRANSFER'
        : (_flowDirection == 'INCOME' ? 'INFLOW' : 'OUTFLOW');

    final List<TransactionSplit> finalSplits = [];
    if (_flowDirection != 'TRANSFER') {
      if (_isSplitEnabled) {
        for (var s in _splits) {
          finalSplits.add(TransactionSplit(
            id: DateTime.now().millisecondsSinceEpoch.toString() + s.hashCode.toString(),
            transactionId: '',
            categoryId: s.categoryId,
            amount: s.amount,
            flowDirection: flow,
            description: _descriptionController.text.trim().isNotEmpty ? _descriptionController.text.trim() : null,
          ));
        }
      } else {
        finalSplits.add(TransactionSplit(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          transactionId: '',
          categoryId: _selectedCategoryId!,
          amount: amount,
          flowDirection: flow,
          description: _descriptionController.text.trim().isNotEmpty ? _descriptionController.text.trim() : null,
        ));
      }
    }

    // Save or Update
    final txType = _flowDirection == 'TRANSFER'
        ? 'TRANSFER'
        : (_flowDirection == 'INCOME' ? 'INCOME' : 'EXPENSE');
    final desc = _descriptionController.text.trim().isNotEmpty
        ? _descriptionController.text.trim()
        : null;

    if (_isEditing) {
      await ref.read(transactionsProvider.notifier).updateTransaction(
            id: widget.existingTransaction!.id,
            flowDirection: flow,
            transactionType: txType,
            amount: amount,
            categoryId: _flowDirection == 'TRANSFER' ? null : (_isSplitEnabled ? null : _selectedCategoryId),
            accountId: _selectedAccountId!,
            transferTargetAccountId: _flowDirection == 'TRANSFER' ? _selectedTargetAccountId : null,
            baseCurrencyAmount: amount,
            exchangeRate: 1.0,
            timestamp: _selectedTimestamp,
            description: desc,
            isTaxDeductible: _flowDirection == 'EXPENSE' ? _isTaxDeductible : false,
            splits: finalSplits,
          );
    } else {
      await ref.read(transactionsProvider.notifier).addTransaction(
            flowDirection: flow,
            transactionType: txType,
            amount: amount,
            categoryId: _flowDirection == 'TRANSFER' ? null : (_isSplitEnabled ? null : _selectedCategoryId),
            accountId: _selectedAccountId!,
            transferTargetAccountId: _flowDirection == 'TRANSFER' ? _selectedTargetAccountId : null,
            baseCurrencyAmount: amount,
            exchangeRate: 1.0,
            timestamp: _selectedTimestamp,
            description: desc,
            isTaxDeductible: _flowDirection == 'EXPENSE' ? _isTaxDeductible : false,
            splits: finalSplits,
          );
    }

    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    final symbol = worldCurrencies[baseCurrency] ?? '\$';

    final filteredCategories = categories.where((cat) => cat.categoryType == _flowDirection).toList();
    final sortedCategories = List<AppCategory>.from(filteredCategories)
      ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    if (_flowDirection != 'TRANSFER' && sortedCategories.isNotEmpty) {
      if (_selectedCategoryId == null || !sortedCategories.any((c) => c.id == _selectedCategoryId)) {
        final defaultCat = sortedCategories.firstWhere((c) => c.isDefault, orElse: () => sortedCategories.first);
        _selectedCategoryId = defaultCat.id;
      }
    }

    if (accounts.isNotEmpty) {
      if (_selectedAccountId == null || !accounts.any((a) => a.id == _selectedAccountId)) {
        final defaultAcc = accounts.firstWhere((a) => a.isDefault, orElse: () => accounts.first);
        _selectedAccountId = defaultAcc.id;
      }
    }

    Color activeAccent;
    if (_flowDirection == 'INCOME') {
      activeAccent = AppTheme.emeraldGreen;
    } else if (_flowDirection == 'TRANSFER') {
      activeAccent = const Color(0xFF6366F1);
    } else {
      activeAccent = const Color(0xFFF43F5E);
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text(
                _isEditing ? 'Edit Transaction' : 'Record Transaction',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
              ),
              const SizedBox(height: 20),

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
              const SizedBox(height: 24),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: activeAccent,
                ),
                decoration: InputDecoration(
                  hintText: '0.00',
                  prefixText: '$symbol ',
                  prefixStyle: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: activeAccent,
                  ),
                  labelText: 'Amount',
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Enter value';
                  final numVal = double.tryParse(val.trim());
                  if (numVal == null || numVal <= 0) return 'Invalid amount';
                  return null;
                },
                onChanged: (val) {
                  setState(() {}); 
                },
              ),
              const SizedBox(height: 20),

              DropdownButtonFormField<String>(
                key: ValueKey('acc_$_selectedAccountId'),
                initialValue: _selectedAccountId,
                decoration: const InputDecoration(
                  labelText: 'Source Account / Payment Method',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                items: accounts.map((acc) {
                  return DropdownMenuItem(
                    value: acc.id,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(color: acc.color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                            Text(acc.name),
                          ],
                        ),
                        if (acc.isDefault)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.goldAccent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star_rounded, size: 12, color: AppTheme.goldAccent),
                                SizedBox(width: 2),
                                Text(
                                  'DEFAULT',
                                  style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: AppTheme.goldAccent),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedAccountId = val;
                  });
                },
              ),
              const SizedBox(height: 20),

              if (_flowDirection == 'TRANSFER') ...[
                DropdownButtonFormField<String>(
                  key: ValueKey('target_acc_$_selectedTargetAccountId'),
                  initialValue: _selectedTargetAccountId,
                  decoration: const InputDecoration(
                    labelText: 'Destination Account',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
                  items: accounts.map((acc) {
                    return DropdownMenuItem(
                      value: acc.id,
                      child: Text(acc.name),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedTargetAccountId = val;
                    });
                  },
                ),
              ] else ...[
                if (!_isSplitEnabled) ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey('cat_${_flowDirection}_$_selectedCategoryId'),
                    initialValue: _selectedCategoryId,
                    decoration: InputDecoration(
                      labelText: _flowDirection == 'INCOME' ? 'Income Category' : 'Expense Category',
                      border: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                    ),
                    items: sortedCategories.map((cat) {
                      return DropdownMenuItem(
                        value: cat.id,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(cat.icon, color: cat.color, size: 20),
                                const SizedBox(width: 10),
                                Text(cat.name),
                              ],
                            ),
                            if (cat.isDefault)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.goldAccent.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.star_rounded, size: 12, color: AppTheme.goldAccent),
                                    SizedBox(width: 2),
                                    Text(
                                      'DEFAULT',
                                      style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: AppTheme.goldAccent),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedCategoryId = val;
                      });
                    },
                  ),
                ],

                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Split / Itemize Bill?',
                      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                    Switch(
                      value: _isSplitEnabled,
                      activeThumbColor: activeAccent,
                      activeTrackColor: activeAccent.withValues(alpha: 0.5),
                      onChanged: (val) {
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

                if (_isSplitEnabled) ...[
                  const SizedBox(height: 12),
                  SplitTransactionList(
                    totalAmount: double.tryParse(_amountController.text.trim()) ?? 0.0,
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

              const SizedBox(height: 16),
              // Date & Time Picker Row
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceSecondary(isDark),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border(isDark)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.calendar_today_rounded, size: 16, color: activeAccent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                DateFormat('dd MMM yyyy').format(_selectedTimestamp),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: InkWell(
                      onTap: _pickTime,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceSecondary(isDark),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border(isDark)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.access_time_rounded, size: 16, color: activeAccent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                DateFormat('HH:mm').format(_selectedTimestamp),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_flowDirection == 'EXPENSE') ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Tax Deductible Expense',
                      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                    Switch.adaptive(
                      value: _isTaxDeductible,
                      activeTrackColor: AppTheme.emeraldGreen,
                      onChanged: (val) => setState(() => _isTaxDeductible = val),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Memo / Notes',
                  hintText: 'e.g. Weekly grocery check',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
              ),

              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saveTransaction,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: activeAccent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(_isEditing ? 'Update Record' : 'Save Record'),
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
}
