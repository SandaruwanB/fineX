import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_icons.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../transactions/transactions_provider.dart';
import '../categories_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  String _selectedType = 'EXPENSE'; // 'EXPENSE' | 'INCOME'

  static const List<IconData> _availableIcons = [
    Icons.restaurant_rounded,
    Icons.shopping_bag_rounded,
    Icons.home_rounded,
    Icons.bolt_rounded,
    Icons.directions_car_rounded,
    Icons.local_gas_station_rounded,
    Icons.movie_filter_rounded,
    Icons.sports_esports_rounded,
    Icons.flight_takeoff_rounded,
    Icons.medical_services_rounded,
    Icons.fitness_center_rounded,
    Icons.school_rounded,
    Icons.work_rounded,
    Icons.payments_rounded,
    Icons.trending_up_rounded,
    Icons.account_balance_rounded,
    Icons.coffee_rounded,
    Icons.pets_rounded,
    Icons.card_giftcard_rounded,
    Icons.receipt_long_rounded,
  ];

  static const List<Color> _availableColors = [
    Color(0xFF10B981), // Emerald
    Color(0xFF38BDF8), // Sky
    Color(0xFFF59E0B), // Amber
    Color(0xFFEF4444), // Crimson
    Color(0xFF8B5CF6), // Violet
    Color(0xFFEC4899), // Rose
    Color(0xFF6366F1), // Indigo
    Color(0xFF64748B), // Slate
  ];

  Future<void> _onRefresh() async {
    await ref.read(categoriesProvider.notifier).loadCategories();
    await ref.read(transactionsProvider.notifier).loadTransactions();
  }

  Color _budgetBarColor(double ratio, Color emerald) {
    if (ratio >= 1.0) return AppTheme.dangerRed;
    if (ratio >= 0.75) return AppTheme.goldAccent;
    return emerald;
  }

  void _showCategoryModal({AppCategory? existing, String? defaultType}) {
    HapticFeedback.lightImpact();
    final isEditing = existing != null;
    final type = existing?.categoryType ?? defaultType ?? _selectedType;
    final isExpense = type == 'EXPENSE';

    final nameController = TextEditingController(text: existing?.name ?? '');
    final budgetController = TextEditingController(
      text: existing != null && existing.budget > 0
          ? (existing.budget == existing.budget.roundToDouble()
              ? existing.budget.toInt().toString()
              : existing.budget.toString())
          : '',
    );

    IconData selectedIcon = existing?.icon ?? _availableIcons.first;
    Color selectedColor = existing?.color ?? _availableColors.first;
    bool isEssential = existing?.isEssential ?? true;
    bool isDefault = existing?.isDefault ?? false;

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
            final textPrimary =
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
            final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
            final borderColor = AppModalSheet.borderColor(isDark);

            return AppModalSheet(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing
                              ? 'Edit Category'
                              : 'New ${isExpense ? 'Expense' : 'Income'} Category',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: textPrimary,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isEditing && !existing.isSystem) ...[
                              InkWell(
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _confirmDeleteCategory(this.context, existing);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppTheme.dangerRed
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 17,
                                    color: AppTheme.dangerRed,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            InkWell(
                              onTap: () => Navigator.pop(ctx),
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
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Category Name
                    TextField(
                      controller: nameController,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Category Name',
                        hintText: isExpense
                            ? 'e.g. Groceries, Fuel, Bills'
                            : 'e.g. Salary, Freelance, Dividends',
                        filled: true,
                        fillColor: secondarySurface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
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

                    // Monthly Budget & Need/Want (Expense Only)
                    if (isExpense) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: budgetController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Monthly Budget Limit (Optional)',
                          hintText: '0.00',
                          filled: true,
                          fillColor: secondarySurface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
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
                      const SizedBox(height: 16),

                      Text(
                        'CLASSIFICATION',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildClassificationTile(
                              title: 'Need',
                              subtitle: 'Bills, Food, Rent',
                              isSelected: isEssential,
                              isDark: isDark,
                              secondarySurface: secondarySurface,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setModalState(() => isEssential = true);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildClassificationTile(
                              title: 'Want',
                              subtitle: 'Dining, Leisure',
                              isSelected: !isEssential,
                              isDark: isDark,
                              secondarySurface: secondarySurface,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setModalState(() => isEssential = false);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Icon Picker
                    Text(
                      'ICON',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 46,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: _availableIcons.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final icon = _availableIcons[idx];
                          final isSelected =
                              selectedIcon.codePoint == icon.codePoint;
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setModalState(() => selectedIcon = icon);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              width: 44,
                              height: 44,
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
                              child: Icon(
                                icon,
                                size: 19,
                                color: isSelected ? emerald : textMuted,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Color Tag Picker
                    Text(
                      'COLOR TAG',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: _availableColors.map((color) {
                        final isSelected =
                            selectedColor.toARGB32() == color.toARGB32();
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setModalState(() => selectedColor = color);
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? (isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A))
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: isSelected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // Default Category Toggle
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: secondarySurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Default Quick Category',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  'Pre-selected for fast logging',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: isDefault,
                            activeTrackColor: emerald,
                            onChanged: (val) {
                              HapticFeedback.selectionClick();
                              setModalState(() => isDefault = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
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
                            onPressed: () {
                              final name = nameController.text.trim();
                              if (name.isEmpty) {
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content:
                                        Text('Please enter a category name.'),
                                  ),
                                );
                                return;
                              }
                              HapticFeedback.mediumImpact();
                              final budget = isExpense
                                  ? (double.tryParse(
                                        budgetController.text.trim(),
                                      ) ??
                                      0.0)
                                  : 0.0;

                              if (isEditing) {
                                ref
                                    .read(categoriesProvider.notifier)
                                    .updateCategory(
                                      id: existing.id,
                                      name: name,
                                      icon: selectedIcon,
                                      budget: budget,
                                      color: selectedColor,
                                      categoryType: type,
                                      parentId: null,
                                      isEssential: isEssential,
                                      isDefault: isDefault,
                                    );
                              } else {
                                ref
                                    .read(categoriesProvider.notifier)
                                    .addCategory(
                                      name: name,
                                      icon: selectedIcon,
                                      budget: budget,
                                      color: selectedColor,
                                      categoryType: type,
                                      parentId: null,
                                      isEssential: isEssential,
                                      isDefault: isDefault,
                                    );
                              }
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isEditing
                                        ? 'Category updated.'
                                        : '"$name" created.',
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: emerald,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              isEditing ? 'Save Changes' : 'Create Category',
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
            );
          },
        );
      },
    );
  }

  Widget _buildClassificationTile({
    required String title,
    required String subtitle,
    required bool isSelected,
    required bool isDark,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeFg = isDark ? const Color(0xFF0B0D10) : Colors.white;
    final activeSub = isDark
        ? const Color(0xFF475569)
        : Colors.white.withValues(alpha: 0.72);

    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : secondarySurface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: isSelected ? activeBg : borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: isSelected ? activeFg : textPrimary,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10.5,
                color: isSelected ? activeSub : textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteCategory(BuildContext context, AppCategory category) {
    if (category.isSystem) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '"${category.name}" is a built-in category and cannot be deleted.',
          ),
        ),
      );
      return;
    }

    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Category?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Delete "${category.name}"? Past transactions using this category will remain intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(categoriesProvider.notifier).deleteCategory(category.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('"${category.name}" deleted.')),
              );
            },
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
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final categories = ref.watch(categoriesProvider);
    final transactions = ref.watch(transactionsProvider);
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

    // Compute live this-month spend per expense category
    final Map<String, double> monthSpendByCat = {};
    for (final tx in transactions) {
      if (tx.flowDirection == 'OUTFLOW' &&
          tx.timestamp.year == now.year &&
          tx.timestamp.month == now.month) {
        if (tx.splits.isEmpty) {
          if (tx.categoryId != null) {
            monthSpendByCat[tx.categoryId!] =
                (monthSpendByCat[tx.categoryId!] ?? 0.0) + tx.amount;
          }
        } else {
          for (final s in tx.splits) {
            monthSpendByCat[s.categoryId] =
                (monthSpendByCat[s.categoryId] ?? 0.0) + s.amount;
          }
        }
      }
    }

    final expenseCategories =
        categories.where((c) => c.categoryType == 'EXPENSE').toList();
    final incomeCategories =
        categories.where((c) => c.categoryType == 'INCOME').toList();

    final needsCategories =
        expenseCategories.where((c) => c.isEssential).toList();
    final wantsCategories =
        expenseCategories.where((c) => !c.isEssential).toList();

    double totalBudget = 0.0;
    double totalBudgetedSpent = 0.0;
    for (final cat in expenseCategories) {
      if (cat.budget > 0) {
        totalBudget += cat.budget;
        totalBudgetedSpent += (monthSpendByCat[cat.id] ?? 0.0);
      }
    }
    final double overallRatio =
        totalBudget > 0 ? (totalBudgetedSpent / totalBudget).clamp(0.0, 1.0) : 0.0;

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
            'Categories & Budgets',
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
                // Unified Add Category Button (matches Accounts & Schedules)
                AppActionButton(
                  icon: Icons.add_rounded,
                  label: _selectedType == 'EXPENSE'
                      ? 'Add Expense Category'
                      : 'Add Income Category',
                  isPrimary: true,
                  onTap: () => _showCategoryModal(defaultType: _selectedType),
                ),
                const SizedBox(height: 12),

                // 2-Tab Segmented Switcher (Expenses | Income)
                Container(
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTypeSegment(
                          label: 'Expenses (${expenseCategories.length})',
                          value: 'EXPENSE',
                          isDark: isDark,
                          textMuted: textMuted,
                        ),
                      ),
                      Expanded(
                        child: _buildTypeSegment(
                          label: 'Income (${incomeCategories.length})',
                          value: 'INCOME',
                          isDark: isDark,
                          textMuted: textMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                // Compact Monthly Budget Strip (Only on Expenses when budgets exist)
                if (_selectedType == 'EXPENSE' && totalBudget > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Monthly Budget',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textMuted,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CurrencyDisplay(
                                  amount: totalBudgetedSpent,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: _budgetBarColor(
                                      totalBudgetedSpent / totalBudget,
                                      emerald,
                                    ),
                                  ),
                                ),
                                Text(
                                  ' / ',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textMuted,
                                  ),
                                ),
                                CurrencyDisplay(
                                  amount: totalBudget,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: overallRatio,
                            minHeight: 4,
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : const Color(0xFFE2E8F0),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _budgetBarColor(
                                totalBudgetedSpent / totalBudget,
                                emerald,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                // Grouped Category Cards
                if (_selectedType == 'EXPENSE') ...[
                  if (expenseCategories.isEmpty)
                    _buildEmptyCard(
                      label: 'No Expense Categories',
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                    )
                  else ...[
                    if (needsCategories.isNotEmpty) ...[
                      _buildSectionHeader(
                        title: 'NEEDS (ESSENTIAL)',
                        count: needsCategories.length,
                        textMuted: textMuted,
                      ),
                      const SizedBox(height: 8),
                      _buildCategoryGroupCard(
                        items: needsCategories,
                        monthSpendByCat: monthSpendByCat,
                        isExpense: true,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        emerald: emerald,
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (wantsCategories.isNotEmpty) ...[
                      _buildSectionHeader(
                        title: 'WANTS (DISCRETIONARY)',
                        count: wantsCategories.length,
                        textMuted: textMuted,
                      ),
                      const SizedBox(height: 8),
                      _buildCategoryGroupCard(
                        items: wantsCategories,
                        monthSpendByCat: monthSpendByCat,
                        isExpense: true,
                        isDark: isDark,
                        cardColor: cardColor,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        emerald: emerald,
                      ),
                    ],
                  ],
                ] else ...[
                  if (incomeCategories.isEmpty)
                    _buildEmptyCard(
                      label: 'No Income Categories',
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                    )
                  else ...[
                    _buildSectionHeader(
                      title: 'INCOME STREAMS',
                      count: incomeCategories.length,
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildCategoryGroupCard(
                      items: incomeCategories,
                      monthSpendByCat: monthSpendByCat,
                      isExpense: false,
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

  Widget _buildTypeSegment({
    required String label,
    required String value,
    required bool isDark,
    required Color textMuted,
  }) {
    final isSelected = _selectedType == value;
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeFg = isDark ? const Color(0xFF0B0D10) : Colors.white;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedType = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? activeFg : textMuted,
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
            '$count',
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

  Widget _buildEmptyCard({
    required String label,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 42),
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
            child: Icon(Icons.category_outlined, size: 22, color: textMuted),
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap + above to create your first category.',
            style: TextStyle(fontSize: 12.5, color: textMuted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryGroupCard({
    required List<AppCategory> items,
    required Map<String, double> monthSpendByCat,
    required bool isExpense,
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
            final cat = items[index];
            final isLast = index == items.length - 1;
            final spent = monthSpendByCat[cat.id] ?? 0.0;
            final hasBudget = isExpense && cat.budget > 0;
            final rawRatio = hasBudget ? (spent / cat.budget) : 0.0;
            final barRatio = rawRatio.clamp(0.0, 1.0);
            final barColor = _budgetBarColor(rawRatio, emerald);

            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showCategoryModal(
                      existing: cat,
                      defaultType: cat.categoryType,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          // Monochrome Icon Box with Subtle Color Indicator Dot
                          Stack(
                            clipBehavior: Clip.none,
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
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: cat.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: cardColor,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),

                          // Name, Default Tag & Live Budget Bar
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
                                    if (cat.isDefault) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              emerald.withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          'Default',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: emerald,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                if (hasBudget) ...[
                                  Text(
                                    rawRatio >= 1.0
                                        ? 'Over budget (${(rawRatio * 100).round()}%)'
                                        : '${(rawRatio * 100).round()}% of monthly limit',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: rawRatio >= 1.0
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: rawRatio >= 1.0
                                          ? AppTheme.dangerRed
                                          : textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: barRatio,
                                      minHeight: 3,
                                      backgroundColor: isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : const Color(0xFFE2E8F0),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        barColor,
                                      ),
                                    ),
                                  ),
                                ] else
                                  Text(
                                    isExpense
                                        ? 'No monthly budget set'
                                        : 'Income stream',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Budget Figures
                          if (hasBudget)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                CurrencyDisplay(
                                  amount: spent,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: rawRatio >= 1.0
                                        ? AppTheme.dangerRed
                                        : textPrimary,
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'of ',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: textMuted,
                                      ),
                                    ),
                                    CurrencyDisplay(
                                      amount: cat.budget,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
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
