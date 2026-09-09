import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/currencies.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/fade_slide_transition.dart';
import '../../../core/widgets/main_drawer.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../scheduled_payment_model.dart';
import '../scheduled_payments_provider.dart';

class ScheduledPaymentsPage extends ConsumerStatefulWidget {
  const ScheduledPaymentsPage({super.key});

  @override
  ConsumerState<ScheduledPaymentsPage> createState() => _ScheduledPaymentsPageState();
}

class _ScheduledPaymentsPageState extends ConsumerState<ScheduledPaymentsPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String _selectedFilter = 'ALL'; // 'ALL', 'DAILY', 'MONTHLY', 'ANNUALLY'

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(scheduledPaymentsProvider);
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);

    final filteredSchedules = state.schedules.where((s) {
      if (_selectedFilter == 'ALL') return true;
      return s.frequency == _selectedFilter;
    }).toList();

    return Scaffold(
      key: _scaffoldKey,
      drawer: const MainDrawer(activeRoute: '/schedules'),
      drawerScrimColor: (isDark ? Colors.black : const Color(0xFF0F172A)).withValues(alpha: 0.45),
      backgroundColor: isDark ? AppTheme.darkBg : AppTheme.lightBg,
      appBar: AppBar(
        leading: Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.only(left: 16.0),
            child: Center(
              child: InkWell(
                onTap: () => _scaffoldKey.currentState?.openDrawer(),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Icon(
                    Icons.menu_rounded,
                    size: 20,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          'Payment Schedules',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: isDark ? Colors.white : AppTheme.lightPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Process Due Now',
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.emeraldGreen.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.bolt_rounded, size: 18, color: AppTheme.emeraldGreen),
            ),
            onPressed: () async {
              HapticFeedback.mediumImpact();
              final count = await ref.read(scheduledPaymentsProvider.notifier).processDuePayments();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      count > 0 ? 'Processed $count due payment(s)' : 'All schedules are up to date',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                );
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditScheduleModal(context),
        backgroundColor: AppTheme.emeraldGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded, size: 22),
        label: const Text(
          'New Schedule',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(scheduledPaymentsProvider.notifier).loadAll(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 90),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Pending Approvals Section (If Any)
              if (state.pendingActions.isNotEmpty) ...[
                FadeSlideTransition(
                  delay: Duration.zero,
                  child: _buildPendingApprovalsSection(context, isDark, state.pendingActions, accounts, categories),
                ),
                const SizedBox(height: 16),
              ],

              // Filter Segmented Control Bar
              FadeSlideTransition(
                delay: const Duration(milliseconds: 50),
                child: _buildFilterBar(isDark, state),
              ),
              const SizedBox(height: 14),

              // Schedules List
              if (filteredSchedules.isEmpty)
                FadeSlideTransition(
                  delay: const Duration(milliseconds: 100),
                  child: _buildEmptyState(isDark),
                )
              else
                ...filteredSchedules.map((schedule) {
                  final cat = categories.firstWhere(
                    (c) => c.id == schedule.categoryId,
                    orElse: () => AppCategory(
                      id: '',
                      name: 'General Expense',
                      icon: Icons.payments_rounded,
                      spent: 0,
                      budget: 0,
                      color: AppTheme.emeraldGreen,
                      categoryType: 'EXPENSE',
                    ),
                  );
                  final acc = accounts.firstWhere(
                    (a) => a.id == schedule.accountId,
                    orElse: () => Account(
                      id: '',
                      name: 'Primary Vault',
                      balance: 0,
                      type: 'checking',
                      color: Colors.grey,
                    ),
                  );

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10.0),
                    child: FadeSlideTransition(
                      delay: const Duration(milliseconds: 120),
                      child: _buildScheduleCard(context, isDark, schedule, cat, acc),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingApprovalsSection(
    BuildContext context,
    bool isDark,
    List<PendingPaymentAction> actions,
    List<Account> accounts,
    List<AppCategory> categories,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1A11) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.goldAccent.withValues(alpha: isDark ? 0.35 : 0.45),
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: AppTheme.goldAccent.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.pending_actions_rounded, size: 14, color: AppTheme.goldAccent),
              ),
              const SizedBox(width: 8),
              Text(
                'PENDING APPROVAL (${actions.length})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: AppTheme.goldAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...actions.map((action) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF151923) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          action.title,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Due: ${DateFormat('MMM dd').format(action.dueDate)} • ${action.frequency}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  CurrencyDisplay(
                    amount: action.amount,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () async {
                      HapticFeedback.mediumImpact();
                      await ref.read(scheduledPaymentsProvider.notifier).approvePendingPayment(action);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.emeraldGreen.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.emeraldGreen.withValues(alpha: 0.4)),
                      ),
                      child: const Text(
                        'Post',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.emeraldGreen,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () async {
                      HapticFeedback.lightImpact();
                      await ref.read(scheduledPaymentsProvider.notifier).skipPendingPayment(action);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.close_rounded, size: 14, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFilterBar(bool isDark, ScheduledPaymentsState state) {
    final allCount = state.schedules.length;
    final dailyCount = state.schedules.where((s) => s.frequency == 'DAILY').length;
    final monthlyCount = state.schedules.where((s) => s.frequency == 'MONTHLY').length;
    final annualCount = state.schedules.where((s) => s.frequency == 'ANNUALLY').length;

    final filterItems = [
      {'key': 'ALL', 'label': 'All ($allCount)'},
      {'key': 'DAILY', 'label': 'Daily ($dailyCount)'},
      {'key': 'MONTHLY', 'label': 'Monthly ($monthlyCount)'},
      {'key': 'ANNUALLY', 'label': 'Annually ($annualCount)'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: filterItems.map((item) {
          final isSelected = _selectedFilter == item['key'];
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedFilter = item['key']!);
              },
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.emeraldGreen
                      : (isDark ? const Color(0xFF161C2A) : Colors.white),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.emeraldGreen
                        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppTheme.emeraldGreen.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  item['label']!,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                    fontSize: 12,
                    color: isSelected
                        ? Colors.white
                        : (isDark ? Colors.grey[400] : const Color(0xFF475569)),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildScheduleCard(
    BuildContext context,
    bool isDark,
    ScheduledPayment schedule,
    AppCategory cat,
    Account acc,
  ) {
    final timeStr = DateFormat('hh:mm a').format(
      DateTime(2026, 1, 1, schedule.hour, schedule.minute),
    );

    String recurrenceDetail = '';
    if (schedule.frequency == 'DAILY') {
      recurrenceDetail = 'Daily • $timeStr';
    } else if (schedule.frequency == 'MONTHLY') {
      recurrenceDetail = 'Day ${schedule.dayOfMonth ?? 1} • $timeStr';
    } else {
      final monthName = DateFormat('MMM').format(DateTime(2026, schedule.monthOfYear ?? 1));
      recurrenceDetail = '$monthName ${schedule.dayOfYear ?? 1} • $timeStr';
    }

    final nextDueStr = DateFormat('MMM dd, yyyy').format(schedule.nextDueAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showAddEditScheduleModal(context, existing: schedule),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF131824) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: schedule.isActive
                  ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
                  : (isDark ? const Color(0xFF1E293B).withValues(alpha: 0.4) : const Color(0xFFE2E8F0).withValues(alpha: 0.5)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Icon, Title, Account, Amount & Switch
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cat.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(cat.icon, color: cat.color, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: schedule.isActive
                                ? (isDark ? Colors.white : const Color(0xFF0F172A))
                                : Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: acc.color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              acc.name,
                              style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            // Small Auto / Prompt badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: schedule.isAutoDeduct
                                    ? AppTheme.emeraldGreen.withValues(alpha: 0.12)
                                    : AppTheme.goldAccent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    schedule.isAutoDeduct ? Icons.bolt_rounded : Icons.touch_app_rounded,
                                    size: 10,
                                    color: schedule.isAutoDeduct ? AppTheme.emeraldGreen : AppTheme.goldAccent,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    schedule.isAutoDeduct ? 'Auto' : 'Ask',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: schedule.isAutoDeduct ? AppTheme.emeraldGreen : AppTheme.goldAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CurrencyDisplay(
                        amount: schedule.amount,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: schedule.isActive
                              ? (isDark ? Colors.white : const Color(0xFF0F172A))
                              : Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Transform.scale(
                        scale: 0.72,
                        child: Switch.adaptive(
                          value: schedule.isActive,
                          activeTrackColor: AppTheme.emeraldGreen,
                          onChanged: (val) {
                            HapticFeedback.selectionClick();
                            ref.read(scheduledPaymentsProvider.notifier).toggleActive(schedule.id, val);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              ),
              const SizedBox(height: 8),

              // Footer: Recurrence & Next Due + Quick Menu
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          recurrenceDetail,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Next: $nextDueStr',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.more_horiz_rounded, size: 18, color: Colors.grey),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onSelected: (val) {
                      if (val == 'run') {
                        _runScheduleInstantly(context, schedule);
                      } else if (val == 'edit') {
                        _showAddEditScheduleModal(context, existing: schedule);
                      } else if (val == 'delete') {
                        _deleteSchedule(context, schedule);
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'run',
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 16, color: AppTheme.emeraldGreen),
                            SizedBox(width: 8),
                            Text('Deduct Now', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_rounded, size: 16, color: Colors.grey),
                            SizedBox(width: 8),
                            Text('Edit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 16, color: AppTheme.dangerRed),
                            SizedBox(width: 8),
                            Text('Delete', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.dangerRed, fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40.0),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.schedule_rounded, size: 40, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Scheduled Payments Found',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 6),
            const Text(
              'Create daily, monthly, or annual recurring payments to automate your finances.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _showAddEditScheduleModal(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add New Schedule', style: TextStyle(fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.emeraldGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runScheduleInstantly(BuildContext context, ScheduledPayment schedule) async {
    HapticFeedback.heavyImpact();
    final action = PendingPaymentAction(
      id: 'inst_${DateTime.now().millisecondsSinceEpoch}',
      scheduleId: schedule.id,
      title: schedule.title,
      amount: schedule.amount,
      categoryId: schedule.categoryId,
      accountId: schedule.accountId,
      frequency: schedule.frequency,
      dueDate: DateTime.now(),
      createdAt: DateTime.now(),
    );

    await ref.read(scheduledPaymentsProvider.notifier).approvePendingPayment(action);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deducted ${schedule.amount.toStringAsFixed(2)} for ${schedule.title}'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.emeraldGreen,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Future<void> _deleteSchedule(BuildContext context, ScheduledPayment schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Schedule?'),
        content: Text('Are you sure you want to delete "${schedule.title}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.dangerRed)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(scheduledPaymentsProvider.notifier).deleteSchedule(schedule.id);
    }
  }

  Future<void> _showAddEditScheduleModal(BuildContext context, {ScheduledPayment? existing}) async {
    final isEditing = existing != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    var accounts = ref.read(accountsProvider);
    if (accounts.isEmpty) {
      await ref.read(accountsProvider.notifier).loadAccounts();
      accounts = ref.read(accountsProvider);
    }

    var allCategories = ref.read(categoriesProvider);
    if (allCategories.isEmpty) {
      await ref.read(categoriesProvider.notifier).loadCategories();
      allCategories = ref.read(categoriesProvider);
    }

    final expenseCategories = allCategories.where((c) => c.categoryType == 'EXPENSE').toList();
    final categories = expenseCategories.isNotEmpty ? expenseCategories : allCategories;

    final baseCurrency = ref.read(baseCurrencyProvider);
    final symbol = worldCurrencies[baseCurrency] ?? '\$';

    final titleController = TextEditingController(text: existing?.title ?? '');
    final amountController = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(2) : '',
    );

    String frequency = existing?.frequency ?? 'MONTHLY';

    // Safe account selection
    String? selectedAccountId = existing?.accountId;
    if (selectedAccountId == null || !accounts.any((a) => a.id == selectedAccountId)) {
      final defaultAcc = accounts.where((a) => a.isDefault).firstOrNull;
      selectedAccountId = defaultAcc?.id ?? (accounts.isNotEmpty ? accounts.first.id : null);
    }

    // Safe category selection
    String? selectedCategoryId = existing?.categoryId;
    if (selectedCategoryId == null || !categories.any((c) => c.id == selectedCategoryId)) {
      final defaultCat = categories.where((c) => c.isDefault).firstOrNull;
      selectedCategoryId = defaultCat?.id ?? (categories.isNotEmpty ? categories.first.id : null);
    }

    TimeOfDay selectedTime = existing?.executionTime ?? const TimeOfDay(hour: 12, minute: 0);
    int selectedDayOfMonth = existing?.dayOfMonth ?? 1;
    int selectedMonthOfYear = existing?.monthOfYear ?? DateTime.now().month;
    int selectedDayOfYear = existing?.dayOfYear ?? DateTime.now().day;
    bool isAutoDeduct = existing?.isAutoDeduct ?? true;
    bool notifyOnDeduct = existing?.notifyOnDeduct ?? true;

    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF101726) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
            ),
            padding: EdgeInsets.fromLTRB(
              24,
              16,
              24,
              MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 24,
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEditing ? 'Edit Payment Schedule' : 'Create Payment Schedule',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Title Field
                  TextFormField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Schedule Title / Description',
                      hintText: 'e.g. Netflix Subscription, Rent, Gym',
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Amount Field
                  TextFormField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Amount ($symbol)',
                      hintText: '0.00',
                      prefixText: '$symbol ',
                      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Frequency Selector
                  const Text('Frequency', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: ['DAILY', 'MONTHLY', 'ANNUALLY'].map((f) {
                        final isSel = frequency == f;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => frequency = f),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isSel ? AppTheme.emeraldGreen : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                f,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isSel ? Colors.white : Colors.grey,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Execution Time & Date Selection
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: selectedTime,
                            );
                            if (picked != null) {
                              setModalState(() => selectedTime = picked);
                            }
                          },
                          icon: const Icon(Icons.access_time_rounded, size: 18),
                          label: Text(
                            selectedTime.format(context),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      if (frequency == 'MONTHLY') ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: selectedDayOfMonth,
                            decoration: const InputDecoration(
                              labelText: 'Day of Month',
                              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            items: List.generate(31, (i) => i + 1)
                                .map((d) => DropdownMenuItem(value: d, child: Text('Day $d')))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setModalState(() => selectedDayOfMonth = val);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),

                  if (frequency == 'ANNUALLY') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: selectedMonthOfYear,
                            decoration: const InputDecoration(
                              labelText: 'Month',
                              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            items: List.generate(12, (i) => i + 1)
                                .map((m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(DateFormat('MMMM').format(DateTime(2026, m))),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setModalState(() => selectedMonthOfYear = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: selectedDayOfYear,
                            decoration: const InputDecoration(
                              labelText: 'Day',
                              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            items: List.generate(31, (i) => i + 1)
                                .map((d) => DropdownMenuItem(value: d, child: Text('Day $d')))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setModalState(() => selectedDayOfYear = val);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Account Selector
                  DropdownButtonFormField<String>(
                    initialValue: selectedAccountId,
                    decoration: const InputDecoration(
                      labelText: 'Pay From Account',
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                    items: accounts
                        .map((a) => DropdownMenuItem(
                              value: a.id,
                              child: Row(
                                children: [
                                  Container(width: 10, height: 10, decoration: BoxDecoration(color: a.color, shape: BoxShape.circle)),
                                  const SizedBox(width: 8),
                                  Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedAccountId = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  // Category Selector
                  DropdownButtonFormField<String>(
                    initialValue: selectedCategoryId,
                    decoration: const InputDecoration(
                      labelText: 'Expense Category',
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    ),
                    items: categories
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Row(
                                children: [
                                  Icon(c.icon, size: 16, color: c.color),
                                  const SizedBox(width: 8),
                                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setModalState(() => selectedCategoryId = val);
                    },
                  ),
                  const SizedBox(height: 16),

                  // Auto-Deduct Toggle
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Deduct Payment', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    subtitle: const Text('Automatically post expense transaction when due', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    value: isAutoDeduct,
                    activeTrackColor: AppTheme.emeraldGreen,
                    onChanged: (val) => setModalState(() => isAutoDeduct = val),
                  ),

                  // Notify Toggle
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Notify Me', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    subtitle: const Text('Send notification when payment is processed or due', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    value: notifyOnDeduct,
                    activeTrackColor: AppTheme.emeraldGreen,
                    onChanged: (val) => setModalState(() => notifyOnDeduct = val),
                  ),
                  const SizedBox(height: 20),

                  // Save Button
                  ElevatedButton(
                    onPressed: () async {
                      final title = titleController.text.trim();
                      final amount = double.tryParse(amountController.text.trim()) ?? 0.0;

                      if (title.isEmpty || amount <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please enter a valid title and amount')),
                        );
                        return;
                      }

                      if (selectedAccountId == null || selectedCategoryId == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please select an account and category')),
                        );
                        return;
                      }

                      if (isEditing) {
                        final nextDue = ScheduledPayment.computeNextDue(
                          frequency: frequency,
                          hour: selectedTime.hour,
                          minute: selectedTime.minute,
                          dayOfMonth: selectedDayOfMonth,
                          monthOfYear: selectedMonthOfYear,
                          dayOfYear: selectedDayOfYear,
                        );

                        final updated = existing.copyWith(
                          title: title,
                          amount: amount,
                          categoryId: selectedCategoryId,
                          accountId: selectedAccountId,
                          frequency: frequency,
                          hour: selectedTime.hour,
                          minute: selectedTime.minute,
                          dayOfMonth: selectedDayOfMonth,
                          monthOfYear: selectedMonthOfYear,
                          dayOfYear: selectedDayOfYear,
                          isAutoDeduct: isAutoDeduct,
                          notifyOnDeduct: notifyOnDeduct,
                          nextDueAt: nextDue,
                        );

                        await ref.read(scheduledPaymentsProvider.notifier).updateSchedule(updated);
                      } else {
                        await ref.read(scheduledPaymentsProvider.notifier).addSchedule(
                              title: title,
                              amount: amount,
                              categoryId: selectedCategoryId!,
                              accountId: selectedAccountId!,
                              frequency: frequency,
                              hour: selectedTime.hour,
                              minute: selectedTime.minute,
                              dayOfMonth: selectedDayOfMonth,
                              monthOfYear: selectedMonthOfYear,
                              dayOfYear: selectedDayOfYear,
                              isAutoDeduct: isAutoDeduct,
                              notifyOnDeduct: notifyOnDeduct,
                            );
                      }

                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.emeraldGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      isEditing ? 'Update Schedule' : 'Save Schedule',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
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
