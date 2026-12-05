import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/widgets/main_drawer.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/fade_slide_transition.dart';
import '../../../core/widgets/drawer_blur_wrapper.dart';
import '../../accounts/accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../../scheduled_payments/scheduled_payments_provider.dart';
import '../../transactions/transactions_provider.dart';
import '../../transactions/transaction_model.dart';
import '../../transactions/presentation/add_transaction_modal.dart';
import '../../transactions/presentation/fast_log_modal.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isDrawerOpen = false;
  DateTime? _lastBackPressTime;

  void _openFastLog({String flow = 'OUTFLOW'}) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FastLogModal(initialFlow: flow),
    );
  }

  void _openDetailedEntry() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AddTransactionModal(),
    );
  }

  Future<void> _onRefresh() async {
    await ref.read(scheduledPaymentsProvider.notifier).processDuePayments();
    await ref.read(accountsProvider.notifier).loadAccounts();
    await ref.read(categoriesProvider.notifier).loadCategories();
    await ref.read(transactionsProvider.notifier).loadTransactions();
  }

  void _showTransactionDetail(Transaction tx, AppCategory cat, Account acc, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF101726) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
        ),
        padding: const EdgeInsets.all(24),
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
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cat.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(cat.icon, color: cat.color, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.description ?? cat.name,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tx.timestamp.toIso8601String().substring(0, 16).replaceAll('T', ' ')} • ${acc.name}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                CurrencyDisplay(
                  amount: tx.flowDirection == 'INFLOW' ? tx.amount : -tx.amount,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: tx.flowDirection == 'INFLOW' ? AppTheme.emeraldGreen : (isDark ? Colors.white : Colors.black87),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),

            // Metadata items
            _buildMetaRow('Flow Type', tx.flowDirection, isDark),
            _buildMetaRow('Category', cat.name, isDark),
            _buildMetaRow('Account', acc.name, isDark),
            _buildMetaRow('Tax Status', tx.isTaxDeductible ? 'Tax Deductible' : 'Standard Expense', isDark),

            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await ref.read(transactionsProvider.notifier).deleteTransaction(tx.id);
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.dangerRed),
                    label: const Text('Delete Record', style: TextStyle(color: AppTheme.dangerRed)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.dangerRed),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      minimumSize: const Size(double.infinity, 48),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.wealthGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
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

    // Financial Metrics
    double totalInflow = 0.0;
    double totalOutflow = 0.0;
    for (var tx in transactions) {
      if (tx.flowDirection == 'INFLOW') {
        totalInflow += tx.amount;
      } else if (tx.flowDirection == 'OUTFLOW') {
        totalOutflow += tx.amount;
      }
    }
    final netCashFlow = totalInflow - totalOutflow;
    final savingsRate = totalInflow > 0 ? ((totalInflow - totalOutflow) / totalInflow * 100) : 0.0;

    double liquidTotal = 0.0;
    double liabilityTotal = 0.0;
    for (var acc in accounts) {
      if (acc.type == 'credit') {
        liabilityTotal += acc.balance.abs();
      } else {
        liquidTotal += acc.balance;
      }
    }
    final totalNetWorth = liquidTotal - liabilityTotal;

    // Monthly Growth & Trajectory Calculation
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    double thisMonthInflow = 0.0;
    double thisMonthOutflow = 0.0;
    for (var tx in transactions) {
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
      for (var tx in transactions) {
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
    final List<FlSpot> sparklineSpots = [];
    for (int i = 0; i < 7; i++) {
      if (maxBal == minBal) {
        sparklineSpots.add(FlSpot(i.toDouble(), 5.0));
      } else {
        final normalized = 2.0 + ((dayBalances[i] - minBal) / (maxBal - minBal)) * 6.0;
        sparklineSpots.add(FlSpot(i.toDouble(), normalized));
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Press back again to exit fineX',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                  fontWeight: FontWeight.w700,
                ),
              ),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                ),
              ),
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: const MainDrawer(activeRoute: '/dashboard'),
        bottomNavigationBar: const AppBottomNavBar(activeRoute: '/dashboard'),
        drawerScrimColor: (isDark ? Colors.black : const Color(0xFF0F172A)).withValues(alpha: 0.45),
        onDrawerChanged: (isOpen) {
          if (_isDrawerOpen != isOpen) {
            setState(() => _isDrawerOpen = isOpen);
          }
        },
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
        title: Row(
          children: [
            Text(
              'fineX',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: isDark ? Colors.white : AppTheme.lightPrimary,
              ),
            ),
            const SizedBox(width: 8)
          ],
        ),
        actions: [
          IconButton(
            tooltip: isPrivacyEnabled ? 'Show balances' : 'Hide balances',
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(privacyModeProvider.notifier).togglePrivacyMode();
            },
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Icon(
                isPrivacyEnabled ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                size: 18,
                color: isPrivacyEnabled
                    ? AppTheme.goldAccent
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16, left: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161C2A) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Text(
              baseCurrency,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isDark ? AppTheme.emeraldGreen : AppTheme.lightPrimary,
              ),
            ),
          ),
        ],
      ),
      body: DrawerBlurWrapper(
        isDrawerOpen: _isDrawerOpen,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppTheme.emeraldGreen,
            onRefresh: _onRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pending Scheduled Payments Alert Banner
                    if (scheduledState.pendingActions.isNotEmpty) ...[
                      FadeSlideTransition(
                        delay: Duration.zero,
                        child: _buildPendingPaymentsBanner(isDark, scheduledState.pendingActions.length),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Wealth Hub Hero: Net Worth with Integrated Sparkline Curve
                    FadeSlideTransition(
                      delay: Duration.zero,
                      child: _buildWealthHeroUnit(
                        isDark,
                        totalNetWorth,
                        liquidTotal,
                        liabilityTotal,
                        monthlyGrowthRate,
                        sparklineSpots,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Quick Action Pill Row
                    FadeSlideTransition(
                      delay: const Duration(milliseconds: 40),
                      child: _buildQuickActionsRow(isDark),
                    ),
                    const SizedBox(height: 20),

                    // Executive Summary Dual Cards (Liquidity + Cash Flow)
                    FadeSlideTransition(
                      delay: const Duration(milliseconds: 80),
                      child: _buildExecutiveMetricsRow(isDark, liquidTotal, liabilityTotal, totalInflow, totalOutflow, netCashFlow, savingsRate),
                    ),
                    const SizedBox(height: 26),

                    // Accounts Section Header & Carousel
                    FadeSlideTransition(
                      delay: const Duration(milliseconds: 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Accounts',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => context.go('/accounts'),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  child: Text(
                                    'Manage →',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.emeraldGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildAccountsCarousel(accounts, isDark),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),

                    // Recent Activity Header & List
                    FadeSlideTransition(
                      delay: const Duration(milliseconds: 160),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Recent Activity',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => context.go('/transactions'),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  child: Text(
                                    'See All →',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (transactions.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(32),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF101726) : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Center(
                                child: Column(
                                  children: [
                                    Icon(Icons.receipt_long_rounded, size: 36, color: Colors.grey.withValues(alpha: 0.4)),
                                    const SizedBox(height: 8),
                                    const Text('No transactions recorded yet', style: TextStyle(fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 4),
                                    const Text('Tap Expense, Income, or + below to log in 3 seconds', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                  ],
                                ),
                              ),
                            )
                          else
                            ...transactions.take(8).map((tx) {
                              final cat = categories.firstWhere(
                                (c) => c.id == tx.categoryId,
                                orElse: () => AppCategory(
                                  id: '',
                                  name: tx.flowDirection == 'TRANSFER' ? 'Transfer' : 'General',
                                  icon: tx.flowDirection == 'TRANSFER' ? Icons.swap_horiz_rounded : Icons.payments_rounded,
                                  spent: 0.0,
                                  budget: 0.0,
                                  color: AppTheme.emeraldGreen,
                                  categoryType: 'EXPENSE',
                                ),
                              );

                              final acc = accounts.firstWhere(
                                (a) => a.id == tx.accountId,
                                orElse: () => Account(
                                  id: '',
                                  name: 'Primary Vault',
                                  balance: 0.0,
                                  type: 'checking',
                                  color: Colors.grey,
                                ),
                              );

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10.0),
                                child: Dismissible(
                                  key: ValueKey('dash_tx_${tx.id}'),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    decoration: BoxDecoration(
                                      color: AppTheme.dangerRed.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: AppTheme.dangerRed.withValues(alpha: 0.35)),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Delete',
                                          style: TextStyle(
                                            color: AppTheme.dangerRed,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                          ),
                                        ),
                                        SizedBox(width: 6),
                                        Icon(Icons.delete_outline_rounded, color: AppTheme.dangerRed, size: 20),
                                      ],
                                    ),
                                  ),
                                  onDismissed: (_) async {
                                    HapticFeedback.mediumImpact();
                                    await ref.read(transactionsProvider.notifier).deleteTransaction(tx.id);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Deleted "${tx.description ?? cat.name}"'),
                                          behavior: SnackBarBehavior.floating,
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  },
                                  child: InkWell(
                                    onTap: () => _showTransactionDetail(tx, cat, acc, isDark),
                                    borderRadius: BorderRadius.circular(16),
                                    child: _buildTransactionActivityRow(context, tx, cat, acc, isDark),
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _buildPendingPaymentsBanner(bool isDark, int count) {
    return InkWell(
      onTap: () => context.go('/schedules'),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.goldAccent.withValues(alpha: isDark ? 0.14 : 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.goldAccent.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_active_rounded, color: AppTheme.goldAccent, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count Scheduled Payment${count == 1 ? '' : 's'} Due',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const SizedBox(height: 1),
                  const Text(
                    'Tap to review and approve or skip',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.goldAccent),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsRow(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: _buildQuickActionChip(
            icon: Icons.arrow_upward_rounded,
            label: 'Expense',
            color: AppTheme.dangerRed,
            isDark: isDark,
            onTap: () => _openFastLog(flow: 'OUTFLOW'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildQuickActionChip(
            icon: Icons.arrow_downward_rounded,
            label: 'Income',
            color: AppTheme.emeraldGreen,
            isDark: isDark,
            onTap: () => _openFastLog(flow: 'INFLOW'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildQuickActionChip(
            icon: Icons.swap_horiz_rounded,
            label: 'Transfer',
            color: AppTheme.electricIndigo,
            isDark: isDark,
            onTap: _openDetailedEntry,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildQuickActionChip(
            icon: Icons.schedule_rounded,
            label: 'Schedule',
            color: AppTheme.neonBlue,
            isDark: isDark,
            onTap: () {
              HapticFeedback.selectionClick();
              context.go('/schedules');
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDark ? const Color(0xFF101726) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Hero Unit with Integrated Sparkline ---
  Widget _buildWealthHeroUnit(
    bool isDark,
    double netWorth,
    double liquid,
    double liability,
    double monthlyGrowthRate,
    List<FlSpot> sparklineSpots,
  ) {
    final isPositive = monthlyGrowthRate > 0;
    final isNegative = monthlyGrowthRate < 0;
    final trendColor = isPositive
        ? AppTheme.emeraldGreen
        : (isNegative ? AppTheme.dangerRed : Colors.grey);
    final trendBg = isPositive
        ? AppTheme.wealthGreen.withValues(alpha: 0.15)
        : (isNegative
            ? AppTheme.dangerRed.withValues(alpha: 0.15)
            : Colors.grey.withValues(alpha: 0.15));
    final trendIcon = isPositive
        ? Icons.trending_up_rounded
        : (isNegative ? Icons.trending_down_rounded : Icons.trending_flat_rounded);
    final trendPrefix = isPositive ? '+' : '';
    final trendText = '$trendPrefix${monthlyGrowthRate.toStringAsFixed(1)}% this month';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isDark ? AppTheme.obsidianBlackCard : AppTheme.platinumGradient,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Background Sparkline Graphic
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 90,
            child: Opacity(
              opacity: isDark ? 0.25 : 0.15,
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
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            trendColor.withValues(alpha: 0.4),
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

          Padding(
            padding: const EdgeInsets.all(22.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'TOTAL NET WORTH',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: Colors.grey,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: trendBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          Icon(trendIcon, color: trendColor, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            trendText,
                            style: TextStyle(
                              color: trendColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CurrencyDisplay(
                  amount: netWorth,
                  fitScale: true,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.0,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 14),

                // Liquid vs Liabilities Row
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppTheme.emeraldGreen.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.account_balance_wallet_rounded, size: 14, color: AppTheme.emeraldGreen),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Liquid Assets', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                CurrencyDisplay(
                                  amount: liquid,
                                  fitScale: true,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 28, color: Colors.grey.withValues(alpha: 0.2)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppTheme.dangerRed.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.credit_card_rounded, size: 14, color: AppTheme.dangerRed),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Liabilities', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                CurrencyDisplay(
                                  amount: liability,
                                  fitScale: true,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppTheme.dangerRed),
                                ),
                              ],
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
    );
  }

  // --- Executive Metrics (Liquidity & Cash Flow Dual Row) ---
  Widget _buildExecutiveMetricsRow(
    bool isDark,
    double liquid,
    double liability,
    double inflow,
    double outflow,
    double net,
    double savingsRate,
  ) {
    final rateColor = net >= 0 ? AppTheme.emeraldGreen : AppTheme.dangerRed;

    return Row(
      children: [
        // Cash Flow Card
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF101726) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'NET CASH FLOW',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 0.8),
                    ),
                    Text(
                      '${savingsRate.toStringAsFixed(0)}%',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: rateColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CurrencyDisplay(
                  amount: net,
                  fitScale: true,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: net >= 0 ? AppTheme.emeraldGreen : AppTheme.dangerRed,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.arrow_downward_rounded, size: 12, color: AppTheme.emeraldGreen),
                    const SizedBox(width: 2),
                    Flexible(
                      child: CurrencyDisplay(
                        amount: inflow,
                        withSymbol: false,
                        showSign: false,
                        fitScale: true,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_upward_rounded, size: 12, color: AppTheme.dangerRed),
                    const SizedBox(width: 2),
                    Flexible(
                      child: CurrencyDisplay(
                        amount: outflow,
                        withSymbol: false,
                        showSign: false,
                        fitScale: true,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Total Liquidity Ratio Card
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF101726) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'LIQUIDITY RATIO',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 0.8),
                    ),
                    Icon(Icons.shield_outlined, size: 14, color: AppTheme.emeraldGreen),
                  ],
                ),
                const SizedBox(height: 8),
                CurrencyDisplay(
                  amount: liquid,
                  fitScale: true,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (liquid + liability) > 0 ? (liquid / (liquid + liability)).clamp(0.0, 1.0) : 1.0,
                    backgroundColor: AppTheme.dangerRed.withValues(alpha: 0.3),
                    color: AppTheme.emeraldGreen,
                    minHeight: 5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- Accounts Carousel ---
  Widget _buildAccountsCarousel(List<Account> accounts, bool isDark) {
    if (accounts.isEmpty) return const SizedBox();
    return SizedBox(
      height: 105,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: accounts.length,
        itemBuilder: (context, idx) {
          final acc = accounts[idx];
          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: () => context.go('/accounts'),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 165,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF101726) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: acc.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            acc.name,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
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
                          style: const TextStyle(fontSize: 8.5, color: Colors.grey, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 2),
                        CurrencyDisplay(
                          amount: acc.balance,
                          fitScale: true,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: acc.type == 'credit' ? AppTheme.dangerRed : null,
                          ),
                        ),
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

  // --- Enterprise Transaction Row ---
  Widget _buildTransactionActivityRow(
    BuildContext context,
    Transaction tx,
    AppCategory cat,
    Account acc,
    bool isDark,
  ) {
    final bool isInflow = tx.flowDirection == 'INFLOW';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101726) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cat.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(cat.icon, color: cat.color, size: 18),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.description ?? cat.name,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        acc.name,
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (tx.isTaxDeductible) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppTheme.wealthGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'TAX',
                          style: TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: AppTheme.emeraldGreen),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CurrencyDisplay(
                amount: isInflow ? tx.amount : -tx.amount,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: isInflow ? AppTheme.emeraldGreen : (isDark ? Colors.white : Colors.black87),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tx.timestamp.toIso8601String().substring(0, 10),
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
