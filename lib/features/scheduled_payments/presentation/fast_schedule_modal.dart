import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/currencies.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/widgets/app_components.dart';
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

  bool get _isEditing => widget.existing != null;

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
      _frequency = 'MONTHLY';
      _titleController = TextEditingController();
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);
      _selectedOneTimeDate = DateTime.now();
      _selectedDayOfMonth = DateTime.now().day;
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
          content: Text('Please enter a valid amount greater than 0.'),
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
      await ref
          .read(scheduledPaymentsProvider.notifier)
          .updateSchedule(updated);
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
          content: Text(
            _isEditing
                ? 'Updated schedule "$title".'
                : 'Scheduled "$title" successfully.',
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

    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
    final borderColor = AppModalSheet.borderColor(isDark);

    final expenseCategories =
        categories.where((c) => c.categoryType == 'EXPENSE').toList();
    final sortedCategories = List<AppCategory>.from(
      expenseCategories.isNotEmpty ? expenseCategories : categories,
    )..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0));

    if (_selectedCategoryId == null ||
        !sortedCategories.any((c) => c.id == _selectedCategoryId)) {
      if (sortedCategories.isNotEmpty) {
        final defaultCat = sortedCategories.firstWhere(
          (c) => c.isDefault,
          orElse: () => sortedCategories.first,
        );
        _selectedCategoryId = defaultCat.id;
      }
    }

    if (_selectedAccountId == null ||
        !accounts.any((a) => a.id == _selectedAccountId)) {
      if (accounts.isNotEmpty) {
        final defaultAcc = accounts.firstWhere(
          (a) => a.isDefault,
          orElse: () => accounts.first,
        );
        _selectedAccountId = defaultAcc.id;
      }
    }

    final activeAccount = accounts.firstWhere(
      (a) => a.id == _selectedAccountId,
      orElse: () => accounts.isNotEmpty
          ? accounts.first
          : Account(
              id: '',
              name: 'Default Account',
              balance: 0.0,
              type: 'checking',
              color: Colors.grey,
            ),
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
              color: emerald,
              categoryType: 'EXPENSE',
            ),
    );

    return AppModalSheet(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Row: Title & Account Selector Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isEditing ? 'Edit Schedule' : 'New Schedule',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    letterSpacing: -0.3,
                    color: textPrimary,
                  ),
                ),
                InkWell(
                  onTap: () => _showAccountSelectMenu(context, accounts),
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: secondarySurface,
                      borderRadius: BorderRadius.circular(11),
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
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(
                            activeAccount.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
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
            const SizedBox(height: 14),

            // Frequency Segmented Toggle Bar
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
                    child: _buildFrequencyPill(
                      'One-Time',
                      'ONE_TIME',
                      emerald,
                      textMuted,
                    ),
                  ),
                  Expanded(
                    child: _buildFrequencyPill(
                      'Daily',
                      'DAILY',
                      emerald,
                      textMuted,
                    ),
                  ),
                  Expanded(
                    child: _buildFrequencyPill(
                      'Monthly',
                      'MONTHLY',
                      emerald,
                      textMuted,
                    ),
                  ),
                  Expanded(
                    child: _buildFrequencyPill(
                      'Annually',
                      'ANNUALLY',
                      emerald,
                      textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Hero Display: Big Tabular Amount
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    symbol,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: emerald,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _amountStr,
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: textPrimary,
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
                _buildIncrementChip('+10', 10, secondarySurface, borderColor, textPrimary),
                const SizedBox(width: 8),
                _buildIncrementChip('+50', 50, secondarySurface, borderColor, textPrimary),
                const SizedBox(width: 8),
                _buildIncrementChip('+100', 100, secondarySurface, borderColor, textPrimary),
                const SizedBox(width: 8),
                _buildIncrementChip('+500', 500, secondarySurface, borderColor, textPrimary),
              ],
            ),
            const SizedBox(height: 14),

            // Schedule Title Input
            Container(
              decoration: BoxDecoration(
                color: secondarySurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Row(
                children: [
                  Icon(Icons.edit_note_rounded, size: 19, color: textMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: textPrimary,
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        hintText: _frequency == 'ONE_TIME'
                            ? 'Title (e.g. Electric Bill, Rent)...'
                            : 'Title (e.g. Rent, Internet, Gym)...',
                        hintStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: textMuted,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Recurrence Timing & Automation Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  if (_frequency == 'ONE_TIME') ...[
                    _buildOptionPill(
                      icon: Icons.event_rounded,
                      label: DateFormat('dd MMM yyyy').format(_selectedOneTimeDate),
                      isHighlighted: false,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedOneTimeDate.isBefore(now)
                              ? now
                              : _selectedOneTimeDate,
                          firstDate: now,
                          lastDate: now.add(const Duration(days: 365 * 10)),
                        );
                        if (picked != null) {
                          setState(() => _selectedOneTimeDate = picked);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (_frequency == 'MONTHLY') ...[
                    _buildOptionPill(
                      icon: Icons.calendar_today_rounded,
                      label: 'Day $_selectedDayOfMonth',
                      isHighlighted: false,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                      onTap: () => _showDayOfMonthPicker(context),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (_frequency == 'ANNUALLY') ...[
                    _buildOptionPill(
                      icon: Icons.event_repeat_rounded,
                      label:
                          '${DateFormat('MMM').format(DateTime(2026, _selectedMonthOfYear))} $_selectedDayOfYear',
                      isHighlighted: false,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                      onTap: () => _showAnnualDatePicker(context),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _buildOptionPill(
                    icon: Icons.access_time_rounded,
                    label: _selectedTime.format(context),
                    isHighlighted: false,
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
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
                  ),
                  const SizedBox(width: 8),
                  _buildOptionPill(
                    icon: _isAutoDeduct
                        ? Icons.bolt_rounded
                        : Icons.touch_app_rounded,
                    label: _isAutoDeduct ? 'Auto-Deduct' : 'Ask First',
                    isHighlighted: _isAutoDeduct,
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _isAutoDeduct = !_isAutoDeduct);
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildOptionPill(
                    icon: _notifyOnDeduct
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                    label: _notifyOnDeduct ? 'Notify' : 'Muted',
                    isHighlighted: _notifyOnDeduct,
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _notifyOnDeduct = !_notifyOnDeduct);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Category Selection Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'CATEGORY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: textMuted,
                  ),
                ),
                InkWell(
                  onTap: () =>
                      _showCategorySelectMenu(context, sortedCategories),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'All Categories (${sortedCategories.length})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: emerald,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: emerald,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Horizontal Category Carousel
            SizedBox(
              height: 42,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: sortedCategories.length,
                itemBuilder: (context, idx) {
                  final cat = sortedCategories[idx];
                  final isSelected = _selectedCategoryId == cat.id;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedCategoryId = cat.id);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? emerald.withValues(alpha: 0.14)
                              : secondarySurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? emerald.withValues(alpha: 0.65)
                                : borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat.icon,
                              size: 15,
                              color: isSelected ? emerald : textMuted,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              cat.name,
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                fontSize: 12,
                                color: isSelected ? textPrimary : textMuted,
                              ),
                            ),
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
            _buildNumpadGrid(secondarySurface, borderColor, textPrimary),
            const SizedBox(height: 12),

            // Primary CTA Button
            ElevatedButton.icon(
              onPressed: () => _submitSchedule(activeCategory, activeAccount),
              icon: const Icon(Icons.check_circle_rounded, size: 19),
              label: Text(
                _isEditing
                    ? 'Update Schedule • $symbol$_amountStr'
                    : 'Save Schedule • $symbol$_amountStr',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  letterSpacing: 0.2,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: emerald,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFrequencyPill(
    String label,
    String value,
    Color activeColor,
    Color textMuted,
  ) {
    final isSelected = _frequency == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _frequency = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isSelected ? Colors.white : textMuted,
            fontWeight: FontWeight.w800,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }

  Widget _buildIncrementChip(
    String label,
    double amount,
    Color secondarySurface,
    Color borderColor,
    Color textPrimary,
  ) {
    return InkWell(
      onTap: () => _addQuickAmount(amount),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: secondarySurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
            color: textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildOptionPill({
    required IconData icon,
    required String label,
    required bool isHighlighted,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isHighlighted
              ? emerald.withValues(alpha: 0.14)
              : secondarySurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isHighlighted ? emerald.withValues(alpha: 0.55) : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isHighlighted ? emerald : textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
                color: isHighlighted ? emerald : textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNumpadGrid(
    Color secondarySurface,
    Color borderColor,
    Color textPrimary,
  ) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['.', '0', '<'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            children: row.map((key) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => _onKeypadTap(key),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 43,
                      decoration: BoxDecoration(
                        color: secondarySurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      alignment: Alignment.center,
                      child: key == '<'
                          ? Icon(
                              Icons.backspace_outlined,
                              size: 18,
                              color: textPrimary,
                            )
                          : Text(
                              key,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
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
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        maxHeightFactor: 0.55,
        includeKeyboardInset: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Day of Month',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 14),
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
                        color: isSel ? emerald : secondarySurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$day',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isSel ? Colors.white : textPrimary,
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
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPickerState) => AppModalSheet(
          maxHeightFactor: 0.65,
          includeKeyboardInset: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Month & Day',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 12,
                  itemBuilder: (ctx, i) {
                    final m = i + 1;
                    final isSel = _selectedMonthOfYear == m;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setPickerState(() => _selectedMonthOfYear = m);
                          setState(() => _selectedMonthOfYear = m);
                        },
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSel ? emerald : secondarySurface,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            DateFormat('MMM').format(DateTime(2026, m)),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSel ? Colors.white : textMuted,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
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
                          color: isSel ? emerald : secondarySurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: isSel ? Colors.white : textPrimary,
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
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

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
                    'Select Pay-From Account',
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
                  itemCount: sortedAccounts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final acc = sortedAccounts[index];
                    final isSelected = acc.id == _selectedAccountId;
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
                        setState(() => _selectedAccountId = acc.id);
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

  void _showCategorySelectMenu(
    BuildContext context,
    List<AppCategory> categories,
  ) {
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
                    'Select Category',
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
}
