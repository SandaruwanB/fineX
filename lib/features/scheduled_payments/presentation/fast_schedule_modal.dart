import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/currencies.dart';
import '../../../core/services/preference_service.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../scheduled_payment_model.dart';
import '../scheduled_payments_provider.dart';

class FastScheduleModal extends ConsumerStatefulWidget {
  final ScheduledPayment? existing;
  const FastScheduleModal({super.key, this.existing});

  @override
  ConsumerState<FastScheduleModal> createState() => _FastScheduleModalState();
}

class _FastScheduleModalState extends ConsumerState<FastScheduleModal> {
  late String _amountStr;
  late String _frequency;
  String? _selectedAccountId;
  String? _selectedCategoryId;
  late TextEditingController _titleController;
  late TimeOfDay _selectedTime;
  late DateTime _selectedOneTimeDate;
  late int _selectedDayOfMonth;
  late int _selectedMonthOfYear;
  late int _selectedDayOfYear;
  late bool _isAutoDeduct;
  late bool _notifyOnDeduct;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _amountStr = existing.amount.truncateToDouble() == existing.amount
          ? existing.amount.toInt().toString()
          : existing.amount.toStringAsFixed(2);
      _frequency = existing.frequency;
      _selectedAccountId = existing.accountId;
      _selectedCategoryId = existing.categoryId;
      _titleController = TextEditingController(text: existing.title);
      _selectedTime = existing.executionTime;
      _selectedOneTimeDate = existing.nextDueAt;
      _selectedDayOfMonth = existing.dayOfMonth ?? 1;
      _selectedMonthOfYear = existing.monthOfYear ?? DateTime.now().month;
      _selectedDayOfYear = existing.dayOfYear ?? DateTime.now().day;
      _isAutoDeduct = existing.isAutoDeduct;
      _notifyOnDeduct = existing.notifyOnDeduct;
    } else {
      _amountStr = '0';
      _frequency = 'ONE_TIME';
      _titleController = TextEditingController();
      _selectedTime = const TimeOfDay(hour: 12, minute: 0);
      _selectedOneTimeDate = DateTime.now();
      _selectedDayOfMonth = 1;
      _selectedMonthOfYear = DateTime.now().month;
      _selectedDayOfYear = DateTime.now().day;
      _isAutoDeduct = true;
      _notifyOnDeduct = true;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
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

      if (_amountStr == '0') {
        _amountStr = value;
      } else {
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
      _amountStr = updated.truncateToDouble() == updated
          ? updated.toInt().toString()
          : updated.toStringAsFixed(2);
    });
  }

  Future<void> _submitSchedule(AppCategory category, Account account) async {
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

    String title = _titleController.text.trim();
    if (title.isEmpty) {
      title = '${category.name} Schedule';
    }

    HapticFeedback.heavyImpact();

    final nextDue = ScheduledPayment.computeNextDue(
      frequency: _frequency,
      hour: _selectedTime.hour,
      minute: _selectedTime.minute,
      dayOfMonth: _selectedDayOfMonth,
      monthOfYear: _selectedMonthOfYear,
      dayOfYear: _selectedDayOfYear,
      specificDate: _selectedOneTimeDate,
    );

    if (widget.existing != null) {
      final updated = widget.existing!.copyWith(
        title: title,
        amount: amount,
        categoryId: category.id,
        accountId: account.id,
        frequency: _frequency,
        hour: _selectedTime.hour,
        minute: _selectedTime.minute,
        dayOfMonth: _selectedDayOfMonth,
        monthOfYear: _selectedMonthOfYear,
        dayOfYear: _selectedDayOfYear,
        isAutoDeduct: _isAutoDeduct,
        notifyOnDeduct: _notifyOnDeduct,
        nextDueAt: nextDue,
      );
      await ref.read(scheduledPaymentsProvider.notifier).updateSchedule(updated);
    } else {
      await ref.read(scheduledPaymentsProvider.notifier).addSchedule(
            title: title,
            amount: amount,
            categoryId: category.id,
            accountId: account.id,
            frequency: _frequency,
            hour: _selectedTime.hour,
            minute: _selectedTime.minute,
            dayOfMonth: _selectedDayOfMonth,
            monthOfYear: _selectedMonthOfYear,
            dayOfYear: _selectedDayOfYear,
            specificDate: _selectedOneTimeDate,
            isAutoDeduct: _isAutoDeduct,
            notifyOnDeduct: _notifyOnDeduct,
          );
    }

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
                  widget.existing != null
                      ? 'Updated schedule "$title"'
                      : 'Created $_frequency schedule for $title ($amount)',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
                  overflow: TextOverflow.ellipsis,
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

    final expenseCategories = categories.where((c) => c.categoryType == 'EXPENSE').toList();
    final sortedCategories = List<AppCategory>.from(expenseCategories.isNotEmpty ? expenseCategories : categories)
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
          : Account(id: '', name: 'Default Vault', balance: 0.0, type: 'checking', color: Colors.grey),
    );

    final activeCategory = sortedCategories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => sortedCategories.isNotEmpty
          ? sortedCategories.first
          : AppCategory(
              id: '',
              name: 'Subscription',
              icon: Icons.subscriptions_rounded,
              spent: 0,
              budget: 0,
              color: AppTheme.emeraldGreen,
              categoryType: 'EXPENSE',
            ),
    );

    final primaryColor = AppTheme.emeraldGreen;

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
        physics: const BouncingScrollPhysics(),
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

            // Header Row: Modal Title & Account Selector Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.emeraldGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.calendar_month_rounded, color: AppTheme.emeraldGreen, size: 16),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Schedule Payment',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ],
                ),

                // Account Selector Chip
                InkWell(
                  onTap: () => _showAccountSelectMenu(context, accounts),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: activeAccount.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 85),
                          child: Text(
                            activeAccount.name,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Frequency Segmented Toggle Bar (Full Width)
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
                  Expanded(child: _buildFrequencyPill('One-Time', 'ONE_TIME', AppTheme.emeraldGreen)),
                  Expanded(child: _buildFrequencyPill('Daily', 'DAILY', AppTheme.emeraldGreen)),
                  Expanded(child: _buildFrequencyPill('Monthly', 'MONTHLY', AppTheme.emeraldGreen)),
                  Expanded(child: _buildFrequencyPill('Annually', 'ANNUALLY', AppTheme.emeraldGreen)),
                ],
              ),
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

            // Title / Memo Input Field
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Row(
                children: [
                  const Icon(Icons.edit_note_rounded, size: 20, color: Colors.grey),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: _frequency == 'ONE_TIME'
                            ? 'Payment title (e.g. Electric Bill, Ticket, Rent)...'
                            : 'Recurring title (e.g. Netflix, Gym, Hosting)...',
                        hintStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal, color: Colors.grey),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Recurrence Timing & Options Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  // One-Time Specific Date Picker Pill
                  if (_frequency == 'ONE_TIME') ...[
                    InkWell(
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedOneTimeDate.isBefore(now) ? now : _selectedOneTimeDate,
                          firstDate: now,
                          lastDate: now.add(const Duration(days: 365 * 10)),
                        );
                        if (picked != null) {
                          setState(() => _selectedOneTimeDate = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event_available_rounded, size: 14, color: AppTheme.emeraldGreen),
                            const SizedBox(width: 6),
                            Text(
                              DateFormat('MMM dd, yyyy').format(_selectedOneTimeDate),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],

                  // Time Picker Pill
                  InkWell(
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _selectedTime,
                      );
                      if (picked != null) {
                        setState(() => _selectedTime = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 14, color: AppTheme.emeraldGreen),
                          const SizedBox(width: 6),
                          Text(
                            _selectedTime.format(context),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Monthly Day Picker Pill
                  if (_frequency == 'MONTHLY') ...[
                    InkWell(
                      onTap: () => _showDayOfMonthPicker(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_rounded, size: 14, color: AppTheme.goldAccent),
                            const SizedBox(width: 6),
                            Text(
                              'Day $_selectedDayOfMonth',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],

                  // Annual Month & Day Picker Pill
                  if (_frequency == 'ANNUALLY') ...[
                    InkWell(
                      onTap: () => _showAnnualDatePicker(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event_repeat_rounded, size: 14, color: AppTheme.goldAccent),
                            const SizedBox(width: 6),
                            Text(
                              '${DateFormat('MMM').format(DateTime(2026, _selectedMonthOfYear))} $_selectedDayOfYear',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],

                  // Auto-Deduct Pill Toggle
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _isAutoDeduct = !_isAutoDeduct);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: _isAutoDeduct
                            ? AppTheme.emeraldGreen.withValues(alpha: 0.15)
                            : (isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _isAutoDeduct
                              ? AppTheme.emeraldGreen
                              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isAutoDeduct ? Icons.bolt_rounded : Icons.touch_app_rounded,
                            size: 14,
                            color: _isAutoDeduct ? AppTheme.emeraldGreen : Colors.grey,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isAutoDeduct ? 'Auto-Deduct' : 'Prompt / Ask',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              color: _isAutoDeduct ? AppTheme.emeraldGreen : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Notify Pill Toggle
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _notifyOnDeduct = !_notifyOnDeduct);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: _notifyOnDeduct
                            ? AppTheme.purpleAccent.withValues(alpha: 0.15)
                            : (isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _notifyOnDeduct
                              ? AppTheme.purpleAccent
                              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _notifyOnDeduct ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                            size: 14,
                            color: _notifyOnDeduct ? AppTheme.purpleAccent : Colors.grey,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _notifyOnDeduct ? 'Notify' : 'Mute',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              color: _notifyOnDeduct ? AppTheme.purpleAccent : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
                      'EXPENSE CATEGORY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: Colors.grey.shade500,
                      ),
                    ),
                    const SizedBox(width: 8),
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
                        _submitSchedule(cat, activeAccount);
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

            // Custom Tactical Keypad
            _buildNumpadGrid(isDark),
            const SizedBox(height: 14),

            // Prominent Action Button: Save Schedule
            ElevatedButton.icon(
              onPressed: () => _submitSchedule(activeCategory, activeAccount),
              icon: const Icon(Icons.check_circle_rounded, size: 20),
              label: Text(
                widget.existing != null
                    ? 'Update Schedule • $symbol$_amountStr'
                    : (_frequency == 'ONE_TIME'
                        ? 'Schedule One-Time • $symbol$_amountStr'
                        : (_frequency == 'DAILY'
                            ? 'Save Daily Schedule • $symbol$_amountStr'
                            : (_frequency == 'MONTHLY'
                                ? 'Save Monthly Schedule • $symbol$_amountStr'
                                : 'Save Annual Schedule • $symbol$_amountStr'))),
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

  Widget _buildFrequencyPill(String label, String value, Color color) {
    final isSelected = _frequency == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _frequency = value;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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

  void _showDayOfMonthPicker(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF101726) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
        ),
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewPaddingOf(ctx).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select Day of Month', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 16),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: 31,
                itemBuilder: (ctx, i) {
                  final day = i + 1;
                  final isSel = _selectedDayOfMonth == day;
                  return InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedDayOfMonth = day);
                      Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSel ? AppTheme.emeraldGreen : (isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$day',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: isSel ? Colors.white : (isDark ? Colors.white : Colors.black87),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAnnualDatePicker(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) => Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF101726) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
          ),
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewPaddingOf(ctx).bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select Month & Day', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 12),
              // Month Pills
              SizedBox(
                height: 36,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 12,
                  itemBuilder: (ctx, i) {
                    final m = i + 1;
                    final isSel = _selectedMonthOfYear == m;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6.0),
                      child: InkWell(
                        onTap: () {
                          setPickerState(() => _selectedMonthOfYear = m);
                          setState(() => _selectedMonthOfYear = m);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSel ? AppTheme.emeraldGreen : (isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            DateFormat('MMM').format(DateTime(2026, m)),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isSel ? Colors.white : (isDark ? Colors.grey[300] : Colors.grey[700]),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              // Days Grid
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: 31,
                  itemBuilder: (ctx, i) {
                    final day = i + 1;
                    final isSel = _selectedDayOfYear == day;
                    return InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedDayOfYear = day);
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSel ? AppTheme.emeraldGreen : (isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: isSel ? Colors.white : (isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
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
                      'Select Pay-From Account',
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
                    const Text(
                      'Select Expense Category',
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
                        cat.isEssential ? 'Mandatory Need' : 'Discretionary Want',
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
