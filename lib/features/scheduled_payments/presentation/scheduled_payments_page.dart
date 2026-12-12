import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_icons.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../scheduled_payment_model.dart';
import '../scheduled_payments_provider.dart';
import 'fast_schedule_modal.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

class ScheduledPaymentsPage extends ConsumerStatefulWidget {
  const ScheduledPaymentsPage({super.key});

  @override
  ConsumerState<ScheduledPaymentsPage> createState() =>
      _ScheduledPaymentsPageState();
}

class _ScheduledPaymentsPageState extends ConsumerState<ScheduledPaymentsPage> {
  String _selectedFilter = 'ALL'; // 'ALL', 'ONE_TIME', 'DAILY', 'MONTHLY', 'ANNUALLY'

  Future<void> _onRefresh() async {
    await ref.read(scheduledPaymentsProvider.notifier).loadAll();
  }

  String _relativeDueLabel(ScheduledPayment schedule) {
    if (!schedule.isActive) {
      if (schedule.frequency == 'ONE_TIME' && schedule.lastProcessedAt != null) {
        return 'Completed';
      }
      return 'Paused';
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(
      schedule.nextDueAt.year,
      schedule.nextDueAt.month,
      schedule.nextDueAt.day,
    );
    final diff = dueDay.difference(today).inDays;
    if (diff < 0) return 'Overdue';
    if (diff == 0) return 'Due today';
    if (diff == 1) return 'Tomorrow';
    if (diff <= 7) return 'In $diff days';
    return DateFormat('dd MMM').format(schedule.nextDueAt);
  }

  String _frequencyLabel(String freq) {
    switch (freq) {
      case 'ONE_TIME':
        return 'One-Time';
      case 'DAILY':
        return 'Daily';
      case 'MONTHLY':
        return 'Monthly';
      case 'ANNUALLY':
        return 'Annually';
      default:
        return freq;
    }
  }

  String _scheduleTimingDetail(ScheduledPayment schedule) {
    final timeStr = DateFormat('HH:mm').format(
      DateTime(2026, 1, 1, schedule.hour, schedule.minute),
    );
    switch (schedule.frequency) {
      case 'ONE_TIME':
        return '${DateFormat('dd MMM yyyy').format(schedule.nextDueAt)} at $timeStr';
      case 'DAILY':
        return 'Every day at $timeStr';
      case 'MONTHLY':
        return 'Day ${schedule.dayOfMonth ?? 1} of every month at $timeStr';
      case 'ANNUALLY':
        final m = DateFormat('MMM').format(DateTime(2026, schedule.monthOfYear ?? 1));
        return 'Every $m ${schedule.dayOfYear ?? 1} at $timeStr';
      default:
        return timeStr;
    }
  }

  Future<void> _processDueNow() async {
    HapticFeedback.mediumImpact();
    final count = await ref
        .read(scheduledPaymentsProvider.notifier)
        .processDuePayments();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count > 0
                ? 'Processed $count due ${count == 1 ? 'payment' : 'payments'}.'
                : 'All schedules are up to date.',
          ),
        ),
      );
    }
  }

  Future<void> _runScheduleInstantly(ScheduledPayment schedule) async {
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

    await ref
        .read(scheduledPaymentsProvider.notifier)
        .approvePendingPayment(action);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Posted payment for "${schedule.title}".'),
        ),
      );
    }
  }

  Future<void> _deleteSchedule(ScheduledPayment schedule) async {
    HapticFeedback.lightImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Schedule?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "${schedule.title}"? Past posted transactions will remain in history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(84, 42),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(scheduledPaymentsProvider.notifier)
          .deleteSchedule(schedule.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${schedule.title}" deleted.')),
        );
      }
    }
  }

  void _showAddEditScheduleModal({ScheduledPayment? existing}) {
    HapticFeedback.lightImpact();
    showAppModalSheet<void>(
      context: context,
      builder: (_) => FastScheduleModal(existing: existing),
    );
  }

  void _showScheduleDetailSheet({
    required ScheduledPayment schedule,
    required AppCategory cat,
    required Account acc,
    required bool isDark,
  }) {
    HapticFeedback.selectionClick();
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
    final borderColor = AppModalSheet.borderColor(isDark);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        includeKeyboardInset: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: secondarySurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Icon(cat.icon, size: 20, color: textPrimary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule.title,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_frequencyLabel(schedule.frequency)} • ${schedule.isActive ? 'Active' : 'Paused'}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: schedule.isActive ? emerald : textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  CurrencyDisplay(
                    amount: -schedule.amount,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: schedule.isActive ? AppTheme.dangerRed : textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: borderColor),
              const SizedBox(height: 12),

              _buildDetailRow('Schedule', _scheduleTimingDetail(schedule), textPrimary, textMuted),
              _buildDetailRow(
                'Next Due',
                DateFormat('dd MMM yyyy, HH:mm').format(schedule.nextDueAt),
                textPrimary,
                textMuted,
              ),
              _buildDetailRow('Pay From', acc.name, textPrimary, textMuted),
              _buildDetailRow('Category', cat.name, textPrimary, textMuted),
              _buildDetailRow(
                'Execution',
                schedule.isAutoDeduct ? 'Automatic Deduction' : 'Ask Before Posting',
                textPrimary,
                textMuted,
              ),
              const SizedBox(height: 18),

              // 1-Tap Quick Actions Row
              Row(
                children: [
                  Expanded(
                    child: _buildSheetActionTile(
                      icon: Icons.bolt_rounded,
                      label: 'Pay Now',
                      secondarySurface: emerald.withValues(alpha: 0.14),
                      borderColor: emerald.withValues(alpha: 0.45),
                      textColor: emerald,
                      onTap: () {
                        Navigator.pop(ctx);
                        _runScheduleInstantly(schedule);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildSheetActionTile(
                      icon: schedule.isActive
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      label: schedule.isActive ? 'Pause' : 'Resume',
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textColor: textPrimary,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(scheduledPaymentsProvider.notifier)
                            .toggleActive(schedule.id, !schedule.isActive);
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildSheetActionTile(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textColor: textPrimary,
                      onTap: () {
                        Navigator.pop(ctx);
                        _showAddEditScheduleModal(existing: schedule);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildSheetActionTile(
                      icon: Icons.delete_outline_rounded,
                      label: 'Delete',
                      secondarySurface:
                          AppTheme.dangerRed.withValues(alpha: 0.10),
                      borderColor: AppTheme.dangerRed.withValues(alpha: 0.35),
                      textColor: AppTheme.dangerRed,
                      onTap: () {
                        Navigator.pop(ctx);
                        _deleteSchedule(schedule);
                      },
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
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetActionTile({
    required IconData icon,
    required String label,
    required Color secondarySurface,
    required Color borderColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: secondarySurface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: textColor),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(scheduledPaymentsProvider);
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    final isPrivacyEnabled = ref.watch(privacyModeProvider);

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

    // Compute Estimated Monthly Recurring Commitment across active schedules
    double monthlyEstimate = 0.0;
    int activeCount = 0;
    ScheduledPayment? nextUpcoming;

    for (final s in state.schedules) {
      if (!s.isActive) continue;
      activeCount++;
      if (nextUpcoming == null || s.nextDueAt.isBefore(nextUpcoming.nextDueAt)) {
        nextUpcoming = s;
      }
      switch (s.frequency) {
        case 'DAILY':
          monthlyEstimate += s.amount * 30;
          break;
        case 'MONTHLY':
          monthlyEstimate += s.amount;
          break;
        case 'ANNUALLY':
          monthlyEstimate += s.amount / 12;
          break;
        default:
          break;
      }
    }

    final filteredSchedules = state.schedules.where((s) {
      if (_selectedFilter == 'ALL') return true;
      return s.frequency == _selectedFilter;
    }).toList();

    final activeList = filteredSchedules.where((s) => s.isActive).toList()
      ..sort((a, b) => a.nextDueAt.compareTo(b.nextDueAt));
    final inactiveList = filteredSchedules.where((s) => !s.isActive).toList();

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
            'Schedules',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: textPrimary,
            ),
          ),
          actions: [
            _buildHeaderIconButton(
              icon: isPrivacyEnabled
                  ? AppIcons.privacyHidden
                  : AppIcons.privacyVisible,
              tooltip: isPrivacyEnabled ? 'Show Amounts' : 'Hide Amounts',
              cardColor: cardColor,
              borderColor: borderColor,
              iconColor: textPrimary,
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(privacyModeProvider.notifier).togglePrivacyMode();
              },
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: ResponsiveCenter(
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            color: emerald,
            backgroundColor: cardColor,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomClearance),
              children: [
                // Pending Approvals Banner (if any)
                if (state.pendingActions.isNotEmpty) ...[
                  _buildPendingApprovalsCard(
                    actions: state.pendingActions,
                    isDark: isDark,
                    cardColor: cardColor,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                  ),
                  const SizedBox(height: 14),
                ],

                // Hero Recurring Summary Card
                Container(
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Est. Monthly Recurring',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textMuted,
                            ),
                          ),
                          Text(
                            '$activeCount active',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: emerald,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      CurrencyDisplay(
                        amount: monthlyEstimate,
                        fitScale: true,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.9,
                          color: textPrimary,
                        ),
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
                                  'Next Payment',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  nextUpcoming != null
                                      ? nextUpcoming.title
                                      : 'None scheduled',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                                  'Due Date',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  nextUpcoming != null
                                      ? _relativeDueLabel(nextUpcoming)
                                      : '—',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: nextUpcoming != null
                                        ? emerald
                                        : textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Thumb-Friendly Primary Actions
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _showAddEditScheduleModal(),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_rounded, size: 18, color: emerald),
                              const SizedBox(width: 7),
                              Text(
                                'New Schedule',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _processDueNow,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 18,
                                color: textPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Process Due',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Frequency Filter Strip
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _buildFilterPill(
                        key: 'ALL',
                        label: 'All (${state.schedules.length})',
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildFilterPill(
                        key: 'MONTHLY',
                        label: 'Monthly',
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildFilterPill(
                        key: 'ONE_TIME',
                        label: 'One-Time',
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildFilterPill(
                        key: 'DAILY',
                        label: 'Daily',
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildFilterPill(
                        key: 'ANNUALLY',
                        label: 'Annually',
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Schedules Lists
                if (filteredSchedules.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 42,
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
                            Icons.event_repeat_rounded,
                            size: 22,
                            color: textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No Scheduled Payments',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Automate rent, subscriptions, or bills so you never miss a payment.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (activeList.isNotEmpty) ...[
                    _buildSectionHeader(
                      title: 'UPCOMING & ACTIVE',
                      count: activeList.length,
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildSchedulesGroupCard(
                      items: activeList,
                      accounts: accounts,
                      categories: categories,
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (inactiveList.isNotEmpty) ...[
                    _buildSectionHeader(
                      title: 'PAUSED & COMPLETED',
                      count: inactiveList.length,
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildSchedulesGroupCard(
                      items: inactiveList,
                      accounts: accounts,
                      categories: categories,
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    ),
                  ],
                ],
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

  Widget _buildPendingApprovalsCard({
    required List<PendingPaymentAction> actions,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.goldAccent.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.pending_actions_rounded,
                size: 16,
                color: AppTheme.goldAccent,
              ),
              const SizedBox(width: 8),
              Text(
                'AWAITING CONFIRMATION (${actions.length})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppTheme.goldAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(actions.length, (idx) {
            final action = actions[idx];
            final isLast = idx == actions.length - 1;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              action.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Due ${DateFormat('dd MMM').format(action.dueDate)} • ${_frequencyLabel(action.frequency)}',
                              style: TextStyle(fontSize: 11, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      CurrencyDisplay(
                        amount: -action.amount,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.dangerRed,
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: () async {
                          HapticFeedback.mediumImpact();
                          await ref
                              .read(scheduledPaymentsProvider.notifier)
                              .approvePendingPayment(action);
                        },
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: emerald,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: const Text(
                            'Post',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          await ref
                              .read(scheduledPaymentsProvider.notifier)
                              .skipPendingPayment(action);
                        },
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isLast) Container(height: 1, color: borderColor),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFilterPill({
    required String key,
    required String label,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textMuted,
  }) {
    final isSelected = _selectedFilter == key;
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeFg = isDark ? const Color(0xFF0B0D10) : Colors.white;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedFilter = key);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? activeBg : borderColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? activeFg : textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required Color textMuted,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: textMuted,
            ),
          ),
          Text(
            '$count ${count == 1 ? 'schedule' : 'schedules'}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSchedulesGroupCard({
    required List<ScheduledPayment> items,
    required List<Account> accounts,
    required List<AppCategory> categories,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    return Container(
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
          children: List.generate(items.length, (index) {
            final schedule = items[index];
            final isLast = index == items.length - 1;
            final cat = categories.firstWhere(
              (c) => c.id == schedule.categoryId,
              orElse: () => AppCategory(
                id: '',
                name: 'General',
                icon: Icons.payments_rounded,
                spent: 0,
                budget: 0,
                color: emerald,
                categoryType: 'EXPENSE',
              ),
            );
            final acc = accounts.firstWhere(
              (a) => a.id == schedule.accountId,
              orElse: () => Account(
                id: '',
                name: 'Primary Account',
                balance: 0,
                type: 'checking',
                color: Colors.grey,
              ),
            );

            final dueLabel = _relativeDueLabel(schedule);
            final isDueNow = dueLabel == 'Due today' || dueLabel == 'Overdue';

            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showScheduleDetailSheet(
                      schedule: schedule,
                      cat: cat,
                      acc: acc,
                      isDark: isDark,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          // Monochrome Icon Box
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : const Color(0xFFF4F6F9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Icon(
                              cat.icon,
                              size: 19,
                              color: schedule.isActive ? textPrimary : textMuted,
                            ),
                          ),
                          const SizedBox(width: 13),

                          // Title, Account & Recurrence
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        schedule.title,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: schedule.isActive
                                              ? textPrimary
                                              : textMuted,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5.5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.07)
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        schedule.isAutoDeduct ? 'Auto' : 'Ask',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${acc.name} • ${_frequencyLabel(schedule.frequency)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Amount & Countdown
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              CurrencyDisplay(
                                amount: -schedule.amount,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: schedule.isActive
                                      ? AppTheme.dangerRed
                                      : textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                dueLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isDueNow
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isDueNow ? emerald : textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: textMuted.withValues(alpha: 0.6),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isLast)
                  Padding(
                    padding: const EdgeInsets.only(left: 71, right: 16),
                    child: Container(height: 1, color: borderColor),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
