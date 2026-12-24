import 'package:fl_chart/fl_chart.dart';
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
import '../../transactions/transaction_model.dart';
import '../../transactions/transactions_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

enum AnalyticsHorizon {
  thisMonth,
  past30Days,
  past90Days,
  pastYear,
  allTime,
}

class AnalyticsPage extends ConsumerStatefulWidget {
  const AnalyticsPage({super.key});

  @override
  ConsumerState<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends ConsumerState<AnalyticsPage> {
  AnalyticsHorizon _selectedHorizon = AnalyticsHorizon.thisMonth;
  String _selectedFlow = 'OUTFLOW'; // 'OUTFLOW' (Expenses) | 'INFLOW' (Income)
  String _chartViewType = 'DONUT'; // 'DONUT' | 'TREND'
  int _touchedDonutIndex = -1;

  Future<void> _onRefresh() async {
    await ref.read(transactionsProvider.notifier).loadTransactions();
    await ref.read(categoriesProvider.notifier).loadCategories();
  }

  void _showCategoryDrilldown({
    required AppCategory category,
    required double totalCategoryAmount,
    required List<Transaction> periodTransactions,
    required List<Account> accounts,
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
    final isExpense = _selectedFlow == 'OUTFLOW';

    final matchingTxs = periodTransactions.where((tx) {
      if (tx.flowDirection != _selectedFlow) return false;
      if (tx.splits.isEmpty) {
        return (tx.categoryId ?? 'uncategorized') ==
            (category.id.isEmpty ? 'uncategorized' : category.id);
      }
      return tx.splits.any((s) => s.categoryId == category.id);
    }).toList();

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        maxHeightFactor: 0.78,
        includeKeyboardInset: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: secondarySurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Icon(category.icon, size: 19, color: textPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${matchingTxs.length} ${matchingTxs.length == 1 ? 'transaction' : 'transactions'}',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CurrencyDisplay(
                  amount: isExpense ? -totalCategoryAmount : totalCategoryAmount,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: isExpense ? AppTheme.dangerRed : emerald,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(height: 1, color: borderColor),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: matchingTxs.length,
                separatorBuilder: (_, _) =>
                    Container(height: 1, color: borderColor),
                itemBuilder: (_, idx) {
                  final tx = matchingTxs[idx];
                  final acc = accounts.firstWhere(
                    (a) => a.id == tx.accountId,
                    orElse: () => Account(
                      id: '',
                      name: 'Account',
                      balance: 0,
                      type: 'checking',
                      color: Colors.grey,
                    ),
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tx.description ?? category.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${acc.name} • ${DateFormat('dd MMM, HH:mm').format(tx.timestamp)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        CurrencyDisplay(
                          amount: isExpense ? -tx.amount : tx.amount,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isExpense ? AppTheme.dangerRed : emerald,
                          ),
                        ),
                      ],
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final transactions = ref.watch(transactionsProvider);
    final categories = ref.watch(categoriesProvider);
    final accounts = ref.watch(accountsProvider);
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

    final now = DateTime.now();

    // 1. Filter Transactions by Horizon
    final List<Transaction> periodTransactions = transactions.where((tx) {
      switch (_selectedHorizon) {
        case AnalyticsHorizon.thisMonth:
          return tx.timestamp.year == now.year &&
              tx.timestamp.month == now.month;
        case AnalyticsHorizon.past30Days:
          return tx.timestamp.isAfter(now.subtract(const Duration(days: 30)));
        case AnalyticsHorizon.past90Days:
          return tx.timestamp.isAfter(now.subtract(const Duration(days: 90)));
        case AnalyticsHorizon.pastYear:
          return tx.timestamp.isAfter(now.subtract(const Duration(days: 365)));
        case AnalyticsHorizon.allTime:
          return true;
      }
    }).toList();

    // 2. Aggregate Cash Flow & Category Sums
    double totalInflow = 0.0;
    double totalOutflow = 0.0;
    double essentialOutflow = 0.0;
    double discretionaryOutflow = 0.0;
    final Map<String, double> categorySums = {};

    for (final tx in periodTransactions) {
      if (tx.flowDirection == 'INFLOW') {
        totalInflow += tx.amount;
      } else if (tx.flowDirection == 'OUTFLOW') {
        totalOutflow += tx.amount;

        if (tx.splits.isEmpty) {
          final cat = categories.firstWhere(
            (c) => c.id == tx.categoryId,
            orElse: () => AppCategory(
              id: '',
              name: 'Uncategorized',
              icon: Icons.help_outline_rounded,
              spent: 0,
              budget: 0,
              color: Colors.grey,
              categoryType: 'EXPENSE',
            ),
          );
          if (cat.isEssential) {
            essentialOutflow += tx.amount;
          } else {
            discretionaryOutflow += tx.amount;
          }
        } else {
          for (final split in tx.splits) {
            final cat = categories.firstWhere(
              (c) => c.id == split.categoryId,
              orElse: () => AppCategory(
                id: '',
                name: 'Uncategorized',
                icon: Icons.help_outline_rounded,
                spent: 0,
                budget: 0,
                color: Colors.grey,
                categoryType: 'EXPENSE',
              ),
            );
            if (cat.isEssential) {
              essentialOutflow += split.amount;
            } else {
              discretionaryOutflow += split.amount;
            }
          }
        }
      }

      if (tx.flowDirection == _selectedFlow) {
        if (tx.splits.isEmpty) {
          final catId = tx.categoryId ?? 'uncategorized';
          categorySums[catId] = (categorySums[catId] ?? 0.0) + tx.amount;
        } else {
          for (final split in tx.splits) {
            categorySums[split.categoryId] =
                (categorySums[split.categoryId] ?? 0.0) + split.amount;
          }
        }
      }
    }

    final double netCashFlow = totalInflow - totalOutflow;
    final double savingsRate =
        totalInflow > 0 ? ((totalInflow - totalOutflow) / totalInflow) * 100 : 0.0;
    final double activeTotal =
        _selectedFlow == 'OUTFLOW' ? totalOutflow : totalInflow;

    int daysCount = 30;
    switch (_selectedHorizon) {
      case AnalyticsHorizon.thisMonth:
        daysCount = now.day;
        break;
      case AnalyticsHorizon.past30Days:
        daysCount = 30;
        break;
      case AnalyticsHorizon.past90Days:
        daysCount = 90;
        break;
      case AnalyticsHorizon.pastYear:
        daysCount = 365;
        break;
      case AnalyticsHorizon.allTime:
        if (periodTransactions.isNotEmpty) {
          final oldest = periodTransactions
              .map((t) => t.timestamp)
              .reduce((a, b) => a.isBefore(b) ? a : b);
          daysCount = now.difference(oldest).inDays.clamp(1, 3650);
        }
        break;
    }
    final double avgDailyBurn = daysCount > 0 ? (totalOutflow / daysCount) : 0.0;

    final sortedCategories = categorySums.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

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
            'Analytics',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: textPrimary,
            ),
          ),
          actions: [
            _buildHeaderIconButton(
              icon: _chartViewType == 'DONUT'
                  ? Icons.bar_chart_rounded
                  : Icons.donut_large_rounded,
              tooltip: _chartViewType == 'DONUT'
                  ? '7-Day Trend Chart'
                  : 'Category Ring',
              cardColor: cardColor,
              borderColor: borderColor,
              iconColor: textPrimary,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _chartViewType =
                      _chartViewType == 'DONUT' ? 'TREND' : 'DONUT';
                  _touchedDonutIndex = -1;
                });
              },
            ),
            const SizedBox(width: 8),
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
          maxWidth: AppBreakpoints.isDesktop(MediaQuery.sizeOf(context).width)
              ? AppBreakpoints.maxDesktopContentWidth
              : AppBreakpoints.maxContentWidth,
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            color: emerald,
            backgroundColor: cardColor,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                AppBreakpoints.isDesktop(MediaQuery.sizeOf(context).width)
                    ? 32
                    : bottomClearance,
              ),
              children: [
                // Horizon Filter Strip
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _buildHorizonPill(
                        label: 'This Month',
                        horizon: AnalyticsHorizon.thisMonth,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildHorizonPill(
                        label: '30 Days',
                        horizon: AnalyticsHorizon.past30Days,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildHorizonPill(
                        label: '90 Days',
                        horizon: AnalyticsHorizon.past90Days,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildHorizonPill(
                        label: '1 Year',
                        horizon: AnalyticsHorizon.pastYear,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                      _buildHorizonPill(
                        label: 'All Time',
                        horizon: AnalyticsHorizon.allTime,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textMuted: textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Cash Flow Summary Card
                _buildSummaryCard(
                  netFlow: netCashFlow,
                  savingsRate: savingsRate,
                  inflow: totalInflow,
                  outflow: totalOutflow,
                  avgDailyBurn: avgDailyBurn,
                  isDark: isDark,
                  cardColor: cardColor,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  emerald: emerald,
                ),
                const SizedBox(height: 14),

                // Interactive Chart + Breakdown (2-column Bento on Desktop, stacked on Mobile)
                if (AppBreakpoints.isDesktop(MediaQuery.sizeOf(context).width))
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 11,
                        child: Column(
                          children: [
                            _buildChartCard(
                              sortedCategories: sortedCategories,
                              categories: categories,
                              periodTransactions: periodTransactions,
                              activeTotal: activeTotal,
                              isDark: isDark,
                              cardColor: cardColor,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                              emerald: emerald,
                            ),
                            if (totalInflow > 0 || totalOutflow > 0) ...[
                              const SizedBox(height: 16),
                              _buildBudgetRatioCard(
                                inflow: totalInflow,
                                needs: essentialOutflow,
                                wants: discretionaryOutflow,
                                savings: netCashFlow,
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                emerald: emerald,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 10,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (sortedCategories.isNotEmpty && activeTotal > 0) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _selectedFlow == 'OUTFLOW'
                                          ? 'SPENDING BY CATEGORY'
                                          : 'INCOME BY CATEGORY',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                        color: textMuted,
                                      ),
                                    ),
                                    Text(
                                      '${sortedCategories.length} ${sortedCategories.length == 1 ? 'category' : 'categories'}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildCategoryBreakdownCard(
                                sortedEntries: sortedCategories,
                                categories: categories,
                                periodTransactions: periodTransactions,
                                accounts: accounts,
                                total: activeTotal,
                                isDark: isDark,
                                cardColor: cardColor,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textMuted: textMuted,
                                emerald: emerald,
                              ),
                            ] else
                              Container(
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.pie_chart_outline_rounded,
                                      size: 28,
                                      color: textMuted,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'No category activity for this period',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  )
                else ...[
                  // Mobile / Tablet stacked layout (100% unchanged)
                  _buildChartCard(
                    sortedCategories: sortedCategories,
                    categories: categories,
                    periodTransactions: periodTransactions,
                    activeTotal: activeTotal,
                    isDark: isDark,
                    cardColor: cardColor,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                  ),

                  if (totalInflow > 0 || totalOutflow > 0) ...[
                    const SizedBox(height: 14),
                    _buildBudgetRatioCard(
                      inflow: totalInflow,
                      needs: essentialOutflow,
                      wants: discretionaryOutflow,
                      savings: netCashFlow,
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    ),
                  ],

                  if (sortedCategories.isNotEmpty && activeTotal > 0) ...[
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedFlow == 'OUTFLOW'
                                ? 'SPENDING BY CATEGORY'
                                : 'INCOME BY CATEGORY',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: textMuted,
                            ),
                          ),
                          Text(
                            '${sortedCategories.length} ${sortedCategories.length == 1 ? 'category' : 'categories'}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildCategoryBreakdownCard(
                      sortedEntries: sortedCategories,
                      categories: categories,
                      periodTransactions: periodTransactions,
                      accounts: accounts,
                      total: activeTotal,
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

  Widget _buildHorizonPill({
    required String label,
    required AnalyticsHorizon horizon,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textMuted,
  }) {
    final isSelected = _selectedHorizon == horizon;
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeFg = isDark ? const Color(0xFF0B0D10) : Colors.white;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedHorizon = horizon;
            _touchedDonutIndex = -1;
          });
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

  Widget _buildSummaryCard({
    required double netFlow,
    required double savingsRate,
    required double inflow,
    required double outflow,
    required double avgDailyBurn,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final isPositive = netFlow >= 0;

    return Container(
      padding: const EdgeInsets.all(18),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Net Cash Flow',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textMuted,
                ),
              ),
              if (inflow > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (isPositive ? emerald : AppTheme.dangerRed)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${savingsRate >= 0 ? '+' : ''}${savingsRate.toStringAsFixed(0)}% saved',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isPositive ? emerald : AppTheme.dangerRed,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          CurrencyDisplay(
            amount: netFlow,
            fitScale: true,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: netFlow > 0
                  ? emerald
                  : (netFlow < 0 ? AppTheme.dangerRed : textPrimary),
            ),
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: borderColor),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Income',
                      style: TextStyle(fontSize: 11, color: textMuted),
                    ),
                    const SizedBox(height: 2),
                    CurrencyDisplay(
                      amount: inflow,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: emerald,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 28, color: borderColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spent',
                      style: TextStyle(fontSize: 11, color: textMuted),
                    ),
                    const SizedBox(height: 2),
                    CurrencyDisplay(
                      amount: outflow,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: outflow > 0 ? AppTheme.dangerRed : textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 28, color: borderColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Avg',
                      style: TextStyle(fontSize: 11, color: textMuted),
                    ),
                    const SizedBox(height: 2),
                    CurrencyDisplay(
                      amount: avgDailyBurn,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard({
    required List<MapEntry<String, double>> sortedCategories,
    required List<AppCategory> categories,
    required List<Transaction> periodTransactions,
    required double activeTotal,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final secondarySurface = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFFF4F6F9);
    final isExpense = _selectedFlow == 'OUTFLOW';

    return Container(
      padding: const EdgeInsets.all(18),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Expense vs Income Segmented Switcher
          Container(
            decoration: BoxDecoration(
              color: secondarySurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            padding: const EdgeInsets.all(3),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedFlow = 'OUTFLOW';
                        _touchedDonutIndex = -1;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isExpense
                            ? AppTheme.dangerRed
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Expenses',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isExpense ? Colors.white : textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedFlow = 'INFLOW';
                        _touchedDonutIndex = -1;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: !isExpense ? emerald : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Income',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: !isExpense ? Colors.white : textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (activeTotal <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(
                children: [
                  Icon(
                    Icons.insights_rounded,
                    size: 28,
                    color: textMuted.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No ${isExpense ? 'expenses' : 'income'} recorded in this period.',
                    style: TextStyle(fontSize: 12.5, color: textMuted),
                  ),
                ],
              ),
            )
          else if (_chartViewType == 'DONUT')
            _buildDonutChart(
              sortedEntries: sortedCategories,
              categories: categories,
              total: activeTotal,
              textPrimary: textPrimary,
              textMuted: textMuted,
              emerald: emerald,
            )
          else
            _buildTrendBarChart(
              periodTransactions: periodTransactions,
              textMuted: textMuted,
              emerald: emerald,
              isDark: isDark,
            ),
        ],
      ),
    );
  }

  Widget _buildDonutChart({
    required List<MapEntry<String, double>> sortedEntries,
    required List<AppCategory> categories,
    required double total,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final List<PieChartSectionData> sections = [];
    String centerTitle = '${sortedEntries.length}';
    String centerSubtitle =
        sortedEntries.length == 1 ? 'Category' : 'Categories';

    for (int i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final cat = categories.firstWhere(
        (c) => c.id == entry.key,
        orElse: () => AppCategory(
          id: '',
          name: 'Uncategorized',
          icon: Icons.help_outline_rounded,
          spent: 0,
          budget: 0,
          color: Colors.grey,
          categoryType: _selectedFlow == 'OUTFLOW' ? 'EXPENSE' : 'INCOME',
        ),
      );

      final isTouched = i == _touchedDonutIndex;
      final pct = (entry.value / total) * 100;

      if (isTouched) {
        centerTitle = '${pct.toStringAsFixed(0)}%';
        centerSubtitle = cat.name;
      }

      sections.add(
        PieChartSectionData(
          color: cat.color,
          value: entry.value,
          title: '',
          radius: isTouched ? 30.0 : 23.0,
        ),
      );
    }

    return SizedBox(
      height: 192,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              pieTouchData: PieTouchData(
                touchCallback: (FlTouchEvent event, pieTouchResponse) {
                  setState(() {
                    if (!event.isInterestedForInteractions ||
                        pieTouchResponse == null ||
                        pieTouchResponse.touchedSection == null) {
                      _touchedDonutIndex = -1;
                      return;
                    }
                    _touchedDonutIndex =
                        pieTouchResponse.touchedSection!.touchedSectionIndex;
                  });
                },
              ),
              borderData: FlBorderData(show: false),
              sectionsSpace: 2.5,
              centerSpaceRadius: 58,
              sections: sections,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 100),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  centerSubtitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendBarChart({
    required List<Transaction> periodTransactions,
    required Color textMuted,
    required Color emerald,
    required bool isDark,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<double> inflowBars = List.filled(7, 0.0);
    final List<double> outflowBars = List.filled(7, 0.0);
    final List<String> dayLabels = [];

    for (int i = 6; i >= 0; i--) {
      final date = today.subtract(Duration(days: i));
      dayLabels.add(DateFormat('E').format(date));
    }

    for (final tx in periodTransactions) {
      final txDay =
          DateTime(tx.timestamp.year, tx.timestamp.month, tx.timestamp.day);
      final diffDays = today.difference(txDay).inDays;
      if (diffDays >= 0 && diffDays < 7) {
        final slot = 6 - diffDays;
        if (tx.flowDirection == 'INFLOW') {
          inflowBars[slot] += tx.amount;
        } else if (tx.flowDirection == 'OUTFLOW') {
          outflowBars[slot] += tx.amount;
        }
      }
    }

    double maxY = 100.0;
    for (int i = 0; i < 7; i++) {
      if (inflowBars[i] > maxY) maxY = inflowBars[i];
      if (outflowBars[i] > maxY) maxY = outflowBars[i];
    }
    maxY *= 1.2;

    return SizedBox(
      height: 192,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) =>
                  isDark ? const Color(0xFF1F2736) : const Color(0xFF0F172A),
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final isInflow = rodIndex == 0;
                return BarTooltipItem(
                  '${isInflow ? 'In' : 'Out'} ${rod.toY.toStringAsFixed(0)}',
                  TextStyle(
                    color: isInflow ? emerald : AppTheme.dangerRed,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx >= 0 && idx < dayLabels.length) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        dayLabels[idx],
                        style: TextStyle(
                          fontSize: 10.5,
                          color: textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            leftTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barGroups: List.generate(7, (i) {
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: inflowBars[i],
                  color: emerald,
                  width: 7,
                  borderRadius: BorderRadius.circular(4),
                ),
                BarChartRodData(
                  toY: outflowBars[i],
                  color: AppTheme.dangerRed,
                  width: 7,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildBudgetRatioCard({
    required double inflow,
    required double needs,
    required double wants,
    required double savings,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final double totalExpenses = needs + wants;
    final double baseIncome = inflow > 0 ? inflow : totalExpenses;

    final double needsPct =
        baseIncome > 0 ? ((needs / baseIncome) * 100).clamp(0, 100) : 0.0;
    final double wantsPct =
        baseIncome > 0 ? ((wants / baseIncome) * 100).clamp(0, 100) : 0.0;
    final double savedAmount = savings > 0 ? savings : 0.0;
    final double savedPct =
        baseIncome > 0 ? ((savedAmount / baseIncome) * 100).clamp(0, 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '50 / 30 / 20 Breakdown',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              Text(
                'Needs · Wants · Saved',
                style: TextStyle(fontSize: 11, color: textMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 7,
              child: Row(
                children: [
                  if (needsPct > 0)
                    Flexible(
                      flex: (needsPct * 10).round().clamp(1, 1000),
                      child: Container(color: textPrimary),
                    ),
                  if (wantsPct > 0)
                    Flexible(
                      flex: (wantsPct * 10).round().clamp(1, 1000),
                      child: Container(
                        margin: const EdgeInsets.only(left: 2),
                        color: AppTheme.goldAccent,
                      ),
                    ),
                  if (savedPct > 0)
                    Flexible(
                      flex: (savedPct * 10).round().clamp(1, 1000),
                      child: Container(
                        margin: const EdgeInsets.only(left: 2),
                        color: emerald,
                      ),
                    ),
                  if (needsPct == 0 && wantsPct == 0 && savedPct == 0)
                    Expanded(
                      child: Container(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildRatioColumn(
                  label: 'Needs',
                  pct: needsPct,
                  amount: needs,
                  accent: textPrimary,
                  textMuted: textMuted,
                ),
              ),
              Expanded(
                child: _buildRatioColumn(
                  label: 'Wants',
                  pct: wantsPct,
                  amount: wants,
                  accent: AppTheme.goldAccent,
                  textMuted: textMuted,
                ),
              ),
              Expanded(
                child: _buildRatioColumn(
                  label: 'Saved',
                  pct: savedPct,
                  amount: savedAmount,
                  accent: emerald,
                  textMuted: textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRatioColumn({
    required String label,
    required double pct,
    required double amount,
    required Color accent,
    required Color textMuted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${pct.toStringAsFixed(0)}%',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: accent,
          ),
        ),
        CurrencyDisplay(
          amount: amount,
          fitScale: true,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryBreakdownCard({
    required List<MapEntry<String, double>> sortedEntries,
    required List<AppCategory> categories,
    required List<Transaction> periodTransactions,
    required List<Account> accounts,
    required double total,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final isExpense = _selectedFlow == 'OUTFLOW';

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
          children: List.generate(sortedEntries.length, (index) {
            final entry = sortedEntries[index];
            final isLast = index == sortedEntries.length - 1;
            final amount = entry.value;
            final shareRatio = (amount / total).clamp(0.0, 1.0);
            final pct = shareRatio * 100;

            final cat = categories.firstWhere(
              (c) => c.id == entry.key,
              orElse: () => AppCategory(
                id: '',
                name: 'Uncategorized',
                icon: Icons.category_outlined,
                spent: 0,
                budget: 0,
                color: Colors.grey,
                categoryType: isExpense ? 'EXPENSE' : 'INCOME',
              ),
            );

            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showCategoryDrilldown(
                      category: cat,
                      totalCategoryAmount: amount,
                      periodTransactions: periodTransactions,
                      accounts: accounts,
                      isDark: isDark,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : const Color(0xFFF4F6F9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Icon(
                              cat.icon,
                              size: 18,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        cat.name,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${pct.toStringAsFixed(1)}%',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: shareRatio,
                                    minHeight: 3.5,
                                    backgroundColor: isDark
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : const Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      cat.color,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          CurrencyDisplay(
                            amount: isExpense ? -amount : amount,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: isExpense ? AppTheme.dangerRed : emerald,
                            ),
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
                    padding: const EdgeInsets.only(left: 68, right: 16),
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
