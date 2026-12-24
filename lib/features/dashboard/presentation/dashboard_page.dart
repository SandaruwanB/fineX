import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_icons.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/fade_slide_transition.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../../scheduled_payments/scheduled_payments_provider.dart';
import '../../transactions/presentation/add_transaction_modal.dart';
import '../../transactions/presentation/fast_log_modal.dart';
import '../../transactions/transaction_model.dart';
import '../../transactions/transactions_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  DateTime? _lastBackPressTime;

  void _openFastLog({String flow = 'OUTFLOW'}) {
    HapticFeedback.lightImpact();
    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => FastLogModal(initialFlow: flow),
    );
  }

  Future<void> _onRefresh() async {
    await ref.read(scheduledPaymentsProvider.notifier).processDuePayments();
    await ref.read(accountsProvider.notifier).loadAccounts();
    await ref.read(categoriesProvider.notifier).loadCategories();
    await ref.read(transactionsProvider.notifier).loadTransactions();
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

  void _showTransactionDetail(Transaction tx, AppCategory cat, Account acc, bool isDark) {
    final borderColor = AppModalSheet.borderColor(isDark);
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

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
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFF1F5F9),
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
                  amount: tx.flowDirection == 'INFLOW'
                      ? tx.amount
                      : (tx.flowDirection == 'TRANSFER' ? tx.amount : -tx.amount),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: tx.flowDirection == 'INFLOW'
                        ? emerald
                        : (tx.flowDirection == 'TRANSFER'
                            ? textPrimary
                            : AppTheme.dangerRed),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(height: 1, color: borderColor),
            const SizedBox(height: 12),

            _buildMetaRow('Type', tx.flowDirection == 'INFLOW' ? 'Income' : (tx.flowDirection == 'TRANSFER' ? 'Transfer' : 'Expense'), textPrimary, textMuted),
            _buildMetaRow('Category', cat.name, textPrimary, textMuted),
            _buildMetaRow('Account', acc.name, textPrimary, textMuted),
            if (tx.isTaxDeductible)
              _buildMetaRow('Tax Status', 'Tax Deductible', emerald, textMuted),

            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final confirmed = await _confirmDeleteDialog(tx, cat);
                      if (confirmed) {
                        await ref.read(transactionsProvider.notifier).deleteTransaction(tx.id);
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.dangerRed),
                    label: const Text('Delete', style: TextStyle(color: AppTheme.dangerRed, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppTheme.dangerRed.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                        builder: (_) => AddTransactionModal(existingTransaction: tx),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit', style: TextStyle(fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: emerald,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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

  Widget _buildMetaRow(String label, String value, Color valueColor, Color labelColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: labelColor, fontSize: 13)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: valueColor)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final transactions = ref.watch(transactionsProvider);
    final categories = ref.watch(categoriesProvider);
    final scheduledState = ref.watch(scheduledPaymentsProvider);
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final isPrivacyEnabled = ref.watch(privacyModeProvider);
    final themeMode = ref.watch(themeProvider);
    final isDark = themeMode == ThemeMode.dark;

    final bgColor = isDark ? _kDarkBg : _kLightBg;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFDCE3EC);
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;

    // Account Balances
    double liquidTotal = 0.0;
    double liabilityTotal = 0.0;
    for (final acc in accounts) {
      if (acc.type == 'credit') {
        liabilityTotal += acc.balance.abs();
      } else {
        liquidTotal += acc.balance;
      }
    }
    final totalNetWorth = liquidTotal - liabilityTotal;

    // Monthly Growth & Summary Calculation
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    double thisMonthInflow = 0.0;
    double thisMonthOutflow = 0.0;
    for (final tx in transactions) {
      if (tx.timestamp.isAfter(startOfMonth.subtract(const Duration(milliseconds: 1)))) {
        if (tx.flowDirection == 'INFLOW') {
          thisMonthInflow += tx.amount;
        } else if (tx.flowDirection == 'OUTFLOW') {
          thisMonthOutflow += tx.amount;
        }
      }
    }

    final monthlyNetChange = thisMonthInflow - thisMonthOutflow;
    final startOfMonthNetWorth = totalNetWorth - monthlyNetChange;
    double monthlyGrowthRate = 0.0;
    if (startOfMonthNetWorth > 0) {
      monthlyGrowthRate = (monthlyNetChange / startOfMonthNetWorth) * 100.0;
    } else if (totalNetWorth > 0 && monthlyNetChange > 0) {
      monthlyGrowthRate = 100.0;
    } else if (startOfMonthNetWorth < 0 && monthlyNetChange < 0) {
      monthlyGrowthRate = (monthlyNetChange / startOfMonthNetWorth.abs()) * 100.0;
    } else if (startOfMonthNetWorth == 0 && totalNetWorth > 0) {
      monthlyGrowthRate = 100.0;
    } else if (startOfMonthNetWorth == 0 && totalNetWorth < 0) {
      monthlyGrowthRate = -100.0;
    }

    // Dynamic 7-day sparkline points
    final dayBalances = <double>[];
    for (int i = 6; i >= 0; i--) {
      final dayEnd = DateTime(now.year, now.month, now.day - i, 23, 59, 59);
      double futureDiff = 0.0;
      for (final tx in transactions) {
        if (tx.timestamp.isAfter(dayEnd)) {
          if (tx.flowDirection == 'INFLOW') {
            futureDiff += tx.amount;
          } else if (tx.flowDirection == 'OUTFLOW') {
            futureDiff -= tx.amount;
          }
        }
      }
      dayBalances.add(totalNetWorth - futureDiff);
    }
    final minBal = dayBalances.reduce((a, b) => a < b ? a : b);
    final maxBal = dayBalances.reduce((a, b) => a > b ? a : b);
    final sparklineSpots = <FlSpot>[];
    for (int i = 0; i < 7; i++) {
      if (maxBal == minBal) {
        sparklineSpots.add(FlSpot(i.toDouble(), 5.0));
      } else {
        final normalized = 2.0 + ((dayBalances[i] - minBal) / (maxBal - minBal)) * 6.0;
        sparklineSpots.add(FlSpot(i.toDouble(), normalized));
      }
    }

    final recentTxs = transactions.take(8).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final nowPress = DateTime.now();
        if (_lastBackPressTime == null ||
            nowPress.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = nowPress;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Press back again to exit fineX',
                style: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
              ),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              backgroundColor: cardColor,
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: 20,
          title: Text(
            'fineX',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              color: textPrimary,
            ),
          ),
          actions: [
            // Privacy Mode Eye Toggle
            IconButton(
              tooltip: isPrivacyEnabled ? 'Show balances' : 'Hide balances',
              onPressed: () {
                HapticFeedback.selectionClick();
                ref.read(privacyModeProvider.notifier).togglePrivacyMode();
              },
              icon: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  isPrivacyEnabled ? AppIcons.privacyHidden : AppIcons.privacyVisible,
                  size: 17,
                  color: isPrivacyEnabled ? AppTheme.goldAccent : textPrimary,
                ),
              ),
            ),
            // Currency Pill (1-tap -> Settings)
            Padding(
              padding: const EdgeInsets.only(right: 18, left: 2),
              child: Center(
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    context.go('/settings');
                  },
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: borderColor),
                    ),
                    child: Text(
                      baseCurrency,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: ResponsiveCenter(
          maxWidth: AppBreakpoints.isDesktop(MediaQuery.sizeOf(context).width)
              ? AppBreakpoints.maxDesktopContentWidth
              : AppBreakpoints.maxContentWidth,
          child: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: emerald,
              onRefresh: _onRefresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Pending Scheduled Payments Alert (Only when due)
                      if (scheduledState.pendingActions.isNotEmpty) ...[
                        FadeSlideTransition(
                          delay: Duration.zero,
                          child: _buildPendingPaymentsBanner(
                            isDark,
                            cardColor,
                            borderColor,
                            textPrimary,
                            textMuted,
                            scheduledState.pendingActions.length,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      if (AppBreakpoints.isDesktop(MediaQuery.sizeOf(context).width))
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left Column: Net Worth + Monthly Cash Flow + Quick Actions + Accounts
                            Expanded(
                              flex: 12,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildHeroBalanceCard(
                                    isDark: isDark,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textPrimary: textPrimary,
                                    textMuted: textMuted,
                                    emerald: emerald,
                                    netWorth: totalNetWorth,
                                    liquid: liquidTotal,
                                    liability: liabilityTotal,
                                    monthlyGrowthRate: monthlyGrowthRate,
                                    sparklineSpots: sparklineSpots,
                                  ),
                                  const SizedBox(height: 14),
                                  _buildMonthlySummaryRow(
                                    isDark: isDark,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textPrimary: textPrimary,
                                    textMuted: textMuted,
                                    emerald: emerald,
                                    monthInflow: thisMonthInflow,
                                    monthOutflow: thisMonthOutflow,
                                  ),
                                  const SizedBox(height: 14),
                                  _buildQuickActionsRow(
                                    isDark: isDark,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textPrimary: textPrimary,
                                  ),
                                  const SizedBox(height: 22),
                                  AppSectionHeader(
                                    title: 'Accounts',
                                    actionLabel: 'Manage',
                                    actionColor: textMuted,
                                    onActionTap: () {
                                      HapticFeedback.selectionClick();
                                      context.go('/accounts');
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  _buildAccountsCarousel(
                                    accounts: accounts,
                                    isDark: isDark,
                                    cardColor: cardColor,
                                    borderColor: borderColor,
                                    textPrimary: textPrimary,
                                    textMuted: textMuted,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),
                            // Right Column: Recent Activity immediately visible above the fold
                            Expanded(
                              flex: 10,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppSectionHeader(
                                    title: 'Recent Activity',
                                    actionLabel: 'See All',
                                    actionColor: textMuted,
                                    onActionTap: () {
                                      HapticFeedback.selectionClick();
                                      context.go('/transactions');
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  if (recentTxs.isEmpty)
                                    _buildEmptyActivityCard(
                                      isDark: isDark,
                                      cardColor: cardColor,
                                      borderColor: borderColor,
                                      textPrimary: textPrimary,
                                      textMuted: textMuted,
                                    )
                                  else
                                    _buildUnifiedActivityCard(
                                      recentTxs: recentTxs,
                                      categories: categories,
                                      accounts: accounts,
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
                          ],
                        )
                      else ...[
                        // Mobile / Tablet stacked layout (100% unchanged)
                        // 2. Hero Balance Card (1-tap -> Accounts)
                        FadeSlideTransition(
                          delay: Duration.zero,
                          child: _buildHeroBalanceCard(
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            emerald: emerald,
                            netWorth: totalNetWorth,
                            liquid: liquidTotal,
                            liability: liabilityTotal,
                            monthlyGrowthRate: monthlyGrowthRate,
                            sparklineSpots: sparklineSpots,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 3. Monthly Income & Spent Strip (1-tap -> Analytics)
                        FadeSlideTransition(
                          delay: const Duration(milliseconds: 50),
                          child: _buildMonthlySummaryRow(
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                            textMuted: textMuted,
                            emerald: emerald,
                            monthInflow: thisMonthInflow,
                            monthOutflow: thisMonthOutflow,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 4. Monochrome Quick Action Row
                        FadeSlideTransition(
                          delay: const Duration(milliseconds: 90),
                          child: _buildQuickActionsRow(
                            isDark: isDark,
                            cardColor: cardColor,
                            borderColor: borderColor,
                            textPrimary: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 26),

                        // 5. Accounts Horizontal Strip
                        FadeSlideTransition(
                          delay: const Duration(milliseconds: 120),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppSectionHeader(
                                title: 'Accounts',
                                actionLabel: 'Manage',
                                actionColor: textMuted,
                                onActionTap: () {
                                  HapticFeedback.selectionClick();
                                  context.go('/accounts');
                                },
                              ),
                              const SizedBox(height: 12),
                              _buildAccountsCarousel(
                                accounts: accounts,
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),

                        // 6. Unified Recent Activity Card
                        FadeSlideTransition(
                          delay: const Duration(milliseconds: 150),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppSectionHeader(
                                title: 'Recent Activity',
                                actionLabel: 'See All',
                                actionColor: textMuted,
                                onActionTap: () {
                                  HapticFeedback.selectionClick();
                                  context.go('/transactions');
                                },
                              ),
                              const SizedBox(height: 12),
                              if (recentTxs.isEmpty)
                                _buildEmptyActivityCard(
                                  isDark: isDark,
                                  cardColor: cardColor,
                                  borderColor: borderColor,
                                  textPrimary: textPrimary,
                                  textMuted: textMuted,
                                )
                              else
                                _buildUnifiedActivityCard(
                                  recentTxs: recentTxs,
                                  categories: categories,
                                  accounts: accounts,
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
                      ],

                      // Clearance for floating Menu + Quick Add dock
                      SizedBox(height: MediaQuery.viewPaddingOf(context).bottom + 108),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- Pending Scheduled Payments Strip ---
  Widget _buildPendingPaymentsBanner(
    bool isDark,
    Color cardColor,
    Color borderColor,
    Color textPrimary,
    Color textMuted,
    int count,
  ) {
    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.goldAccent.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          context.go('/schedules');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.notifications_active_outlined, color: AppTheme.goldAccent, size: 19),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count Scheduled Payment${count == 1 ? '' : 's'} Due',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: textPrimary),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Tap to review and approve or skip',
                      style: TextStyle(fontSize: 11, color: textMuted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: textMuted),
            ],
          ),
        ),
      ),
    );
  }

  // --- Executive Hero Balance Card ---
  Widget _buildHeroBalanceCard({
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required double netWorth,
    required double liquid,
    required double liability,
    required double monthlyGrowthRate,
    required List<FlSpot> sparklineSpots,
  }) {
    final isPositive = monthlyGrowthRate > 0;
    final isNegative = monthlyGrowthRate < 0;
    final trendColor = isPositive ? emerald : (isNegative ? AppTheme.dangerRed : textMuted);
    final trendPrefix = isPositive ? '+' : '';
    final trendText = '$trendPrefix${monthlyGrowthRate.toStringAsFixed(1)}% this month';

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.045),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            context.go('/accounts');
          },
          child: Stack(
            children: [
              // Restrained subtle 7-day sparkline curve along bottom edge
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 76,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: isDark ? 0.18 : 0.12,
                    child: LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        borderData: FlBorderData(show: false),
                        minX: 0,
                        maxX: 6,
                        minY: 0,
                        maxY: 10,
                        lineBarsData: [
                          LineChartBarData(
                            spots: sparklineSpots,
                            isCurved: true,
                            color: trendColor,
                            barWidth: 2.2,
                            isStrokeCapRound: true,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                colors: [
                                  trendColor.withValues(alpha: 0.30),
                                  trendColor.withValues(alpha: 0.0),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Balance',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textMuted,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: trendColor.withValues(alpha: isDark ? 0.14 : 0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            trendText,
                            style: TextStyle(
                              color: trendColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CurrencyDisplay(
                      amount: netWorth,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.1,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(height: 1, color: borderColor),
                    const SizedBox(height: 14),

                    // Clean 2-Column Breakdown: Cash & Bank vs Credit & Debt
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cash & Bank',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textMuted),
                              ),
                              const SizedBox(height: 3),
                              CurrencyDisplay(
                                amount: liquid,
                                fitScale: true,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 28, color: borderColor),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Credit & Debt',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textMuted),
                              ),
                              const SizedBox(height: 3),
                              CurrencyDisplay(
                                amount: liability,
                                fitScale: true,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: liability > 0 ? AppTheme.dangerRed : textPrimary,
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
            ],
          ),
        ),
      ),
    );
  }

  // --- Monthly Summary Strip (Income & Spent) ---
  Widget _buildMonthlySummaryRow({
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required double monthInflow,
    required double monthOutflow,
  }) {
    final spendRatio = monthInflow > 0
        ? (monthOutflow / monthInflow).clamp(0.0, 1.0)
        : (monthOutflow > 0 ? 1.0 : 0.0);

    BoxDecoration tileDecoration() => BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.035),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        );

    return Row(
      children: [
        // Income Card
        Expanded(
          child: Container(
            decoration: tileDecoration(),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.go('/analytics');
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(AppIcons.income, size: 15, color: emerald),
                          const SizedBox(width: 6),
                          Text(
                            'Income',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      CurrencyDisplay(
                        amount: monthInflow,
                        fitScale: true,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: emerald,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'This month',
                        style: TextStyle(fontSize: 10.5, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Spent Card
        Expanded(
          child: Container(
            decoration: tileDecoration(),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.go('/analytics');
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(AppIcons.expense, size: 15, color: AppTheme.dangerRed),
                          const SizedBox(width: 6),
                          Text(
                            'Spent',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      CurrencyDisplay(
                        amount: monthOutflow,
                        fitScale: true,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 9),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: spendRatio,
                          backgroundColor: borderColor,
                          color: spendRatio > 0.85 ? AppTheme.dangerRed : emerald,
                          minHeight: 3.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- Monochrome Quick Actions Strip ---
  Widget _buildQuickActionsRow({
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
  }) {
    Widget buildAction(IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: textPrimary),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        buildAction(AppIcons.expense, 'Expense', () => _openFastLog(flow: 'OUTFLOW')),
        const SizedBox(width: 8),
        buildAction(AppIcons.income, 'Income', () => _openFastLog(flow: 'INFLOW')),
        const SizedBox(width: 8),
        buildAction(AppIcons.transfer, 'Transfer', () => _openFastLog(flow: 'TRANSFER')),
        const SizedBox(width: 8),
        buildAction(AppIcons.schedules, 'Schedule', () {
          HapticFeedback.selectionClick();
          context.go('/schedules');
        }),
      ],
    );
  }

  // --- Clean Accounts Horizontal Carousel ---
  Widget _buildAccountsCarousel({
    required List<Account> accounts,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
  }) {
    if (accounts.isEmpty) return const SizedBox();
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);

    return SizedBox(
      height: 100 * textScale,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: accounts.length + 1,
        itemBuilder: (context, idx) {
          if (idx == accounts.length) {
            return Container(
              width: 116,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    context.go('/accounts');
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(AppIcons.add, size: 22, color: textMuted),
                      const SizedBox(height: 6),
                      Text(
                        'Add Account',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final acc = accounts[idx];
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Container(
              width: 158,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor, width: 1),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    context.go('/accounts');
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: acc.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                acc.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              acc.type.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9,
                                color: textMuted,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 2),
                            CurrencyDisplay(
                              amount: acc.balance,
                              fitScale: true,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: acc.type == 'credit' ? AppTheme.dangerRed : textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --- Empty Activity Card ---
  Widget _buildEmptyActivityCard({
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        children: [
          Icon(AppIcons.history, size: 32, color: textMuted.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(
            'No transactions yet',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap + below to log your first expense or income.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
        ],
      ),
    );
  }

  // --- Unified Recent Activity List Card (Apple Wallet / Revolut Style) ---
  Widget _buildUnifiedActivityCard({
    required List<Transaction> recentTxs,
    required List<AppCategory> categories,
    required List<Account> accounts,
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
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.035),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(recentTxs.length, (index) {
          final tx = recentTxs[index];
          final isLast = index == recentTxs.length - 1;
          final isInflow = tx.flowDirection == 'INFLOW';

          final cat = categories.firstWhere(
            (c) => c.id == tx.categoryId,
            orElse: () => AppCategory(
              id: '',
              name: tx.flowDirection == 'TRANSFER' ? 'Transfer' : 'General',
              icon: tx.flowDirection == 'TRANSFER'
                  ? Icons.swap_horiz_rounded
                  : Icons.payments_rounded,
              spent: 0.0,
              budget: 0.0,
              color: emerald,
              categoryType: 'EXPENSE',
            ),
          );

          final acc = accounts.firstWhere(
            (a) => a.id == tx.accountId,
            orElse: () => Account(
              id: '',
              name: 'Primary Account',
              balance: 0.0,
              type: 'checking',
              color: Colors.grey,
            ),
          );

          return Column(
            children: [
              Dismissible(
                key: ValueKey('dash_tx_${tx.id}'),
                direction: DismissDirection.endToStart,
                dismissThresholds: const {DismissDirection.endToStart: 0.45},
                confirmDismiss: (_) => _confirmDeleteDialog(tx, cat),
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  color: AppTheme.dangerRed.withValues(alpha: 0.14),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Delete',
                        style: TextStyle(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.delete_outline_rounded, color: AppTheme.dangerRed, size: 19),
                    ],
                  ),
                ),
                onDismissed: (_) async {
                  HapticFeedback.mediumImpact();
                  await ref.read(transactionsProvider.notifier).deleteTransaction(tx.id);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Deleted "${tx.description ?? cat.name}"'),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showTransactionDetail(tx, cat, acc, isDark),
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
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor, width: 0.8),
                            ),
                            child: Icon(cat.icon, color: textPrimary, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tx.description ?? cat.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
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
                                        acc.name,
                                        style: TextStyle(fontSize: 11, color: textMuted),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (tx.isTaxDeductible) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: emerald.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'TAX',
                                          style: TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w800,
                                            color: emerald,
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
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              CurrencyDisplay(
                                amount: isInflow
                                    ? tx.amount
                                    : (tx.flowDirection == 'TRANSFER'
                                        ? tx.amount
                                        : -tx.amount),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: isInflow
                                      ? emerald
                                      : (tx.flowDirection == 'TRANSFER'
                                          ? textPrimary
                                          : AppTheme.dangerRed),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                DateFormat('dd MMM').format(tx.timestamp),
                                style: TextStyle(fontSize: 10.5, color: textMuted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!isLast)
                Padding(
                  padding: const EdgeInsets.only(left: 68),
                  child: Container(height: 1, color: borderColor),
                ),
            ],
          );
        }),
      ),
    );
  }
}
