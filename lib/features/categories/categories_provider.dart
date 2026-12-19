import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/db_helper.dart';
import '../../core/theme/app_theme.dart';

class AppCategory {
  final String id;
  final String name;
  final IconData icon;
  final double budget;
  final double spent;
  final Color color;
  final String categoryType; // 'EXPENSE' | 'INCOME' | 'TRANSFER'
  final String? parentId;
  final bool? _isEssential; // True: Essential/Mandatory (Need), False: Discretionary/Optional (Want)
  final bool? _isDefault; // True: Default category for quick/fast transactions
  final bool? _isSystem; // True: System-reserved category (e.g. Loan Interest)

  bool get isEssential => _isEssential ?? true;
  bool get isDefault => _isDefault ?? false;
  bool get isSystem => _isSystem ?? false;

  AppCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.spent,
    required this.budget,
    required this.color,
    required this.categoryType,
    this.parentId,
    bool isEssential = true,
    bool isDefault = false,
    bool isSystem = false,
  })  : _isEssential = isEssential,
        _isDefault = isDefault,
        _isSystem = isSystem;

  AppCategory copyWith({
    String? id,
    String? name,
    IconData? icon,
    double? budget,
    double? spent,
    Color? color,
    String? categoryType,
    String? parentId,
    bool? isEssential,
    bool? isDefault,
    bool? isSystem,
  }) {
    return AppCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      budget: budget ?? this.budget,
      spent: spent ?? this.spent,
      color: color ?? this.color,
      categoryType: categoryType ?? this.categoryType,
      parentId: parentId ?? this.parentId,
      isEssential: isEssential ?? this.isEssential,
      isDefault: isDefault ?? this.isDefault,
      isSystem: isSystem ?? this.isSystem,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon.codePoint,
      'budget': budget,
      'spent': spent,
      'color': color.toARGB32(),
      'category_type': categoryType,
      'parent_id': parentId,
      'is_essential': isEssential ? 1 : 0,
      'is_default': isDefault ? 1 : 0,
      'is_system': isSystem ? 1 : 0,
    };
  }

  factory AppCategory.fromMap(Map<String, dynamic> map) {
    return AppCategory(
      id: map['id'] as String,
      name: map['name'] as String,
      icon: CategoryIconHelper.getIcon(map['icon'] as int?),
      budget: (map['budget'] as num).toDouble(),
      spent: (map['spent'] as num).toDouble(),
      color: Color(map['color'] as int),
      categoryType: map['category_type'] as String? ?? 'EXPENSE',
      parentId: map['parent_id'] as String?,
      isEssential: map['is_essential'] == null || map['is_essential'] == 1 || map['is_essential'] == true,
      isDefault: map['is_default'] == 1 || map['is_default'] == true,
      isSystem: map['is_system'] == 1 || map['is_system'] == true,
    );
  }
}

class CategoryIconHelper {
  static const List<IconData> allSupportedIcons = [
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
    Icons.savings_rounded,
    Icons.category_rounded,
    Icons.swap_horiz_rounded,
    Icons.credit_card_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.fastfood_rounded,
    Icons.local_cafe_rounded,
    Icons.local_grocery_store_rounded,
    Icons.phone_android_rounded,
    Icons.wifi_rounded,
    Icons.build_rounded,
    Icons.cleaning_services_rounded,
    Icons.family_restroom_rounded,
    Icons.child_care_rounded,
    Icons.local_hospital_rounded,
    Icons.medication_rounded,
    Icons.beach_access_rounded,
    Icons.theater_comedy_rounded,
    Icons.music_note_rounded,
    Icons.book_rounded,
    Icons.menu_book_rounded,
    Icons.computer_rounded,
    Icons.laptop_rounded,
    Icons.attach_money_rounded,
    Icons.currency_exchange_rounded,
    Icons.monetization_on_rounded,
    Icons.card_membership_rounded,
    Icons.redeem_rounded,
    Icons.volunteer_activism_rounded,
    Icons.help_outline_rounded,
    Icons.more_horiz_rounded,
  ];

  static IconData getIcon(int? codePoint) {
    if (codePoint == null) return Icons.category_rounded;
    for (final icon in allSupportedIcons) {
      if (icon.codePoint == codePoint) {
        return icon;
      }
    }
    return Icons.category_rounded;
  }
}

class CategoriesNotifier extends StateNotifier<List<AppCategory>> {
  CategoriesNotifier() : super([]) {
    loadCategories();
  }

  static final List<AppCategory> _initialCategories = [
    // 10 Default Expense Categories
    AppCategory(
      id: 'food',
      name: 'Food & Dining',
      icon: Icons.restaurant_rounded,
      budget: 800.0,
      spent: 0.0,
      color: AppTheme.goldAccent,
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: true,
    ),
    AppCategory(
      id: 'transport',
      name: 'Transportation',
      icon: Icons.directions_car_rounded,
      budget: 400.0,
      spent: 0.0,
      color: const Color(0xFF8B5CF6),
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'utilities',
      name: 'Utilities & Bills',
      icon: Icons.bolt_rounded,
      budget: 300.0,
      spent: 0.0,
      color: AppTheme.neonBlue,
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'housing',
      name: 'Housing & Rent',
      icon: Icons.home_rounded,
      budget: 1500.0,
      spent: 0.0,
      color: AppTheme.dangerRed,
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'shopping',
      name: 'Shopping & Lifestyle',
      icon: Icons.shopping_bag_rounded,
      budget: 350.0,
      spent: 0.0,
      color: const Color(0xFFF59E0B),
      categoryType: 'EXPENSE',
      isEssential: false,
      isDefault: false,
    ),
    AppCategory(
      id: 'healthcare',
      name: 'Healthcare & Medical',
      icon: Icons.medical_services_rounded,
      budget: 250.0,
      spent: 0.0,
      color: const Color(0xFF10B981),
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'entertainment',
      name: 'Entertainment',
      icon: Icons.movie_filter_rounded,
      budget: 400.0,
      spent: 0.0,
      color: const Color(0xFFEC4899),
      categoryType: 'EXPENSE',
      isEssential: false,
      isDefault: false,
    ),
    AppCategory(
      id: 'education',
      name: 'Education',
      icon: Icons.school_rounded,
      budget: 200.0,
      spent: 0.0,
      color: const Color(0xFF06B6D4),
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'loan_interest',
      name: 'Loan Interest',
      icon: Icons.account_balance_rounded,
      budget: 0.0,
      spent: 0.0,
      color: const Color(0xFF64748B),
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
      isSystem: true,
    ),
    AppCategory(
      id: 'other_expense',
      name: 'Other Expense',
      icon: Icons.category_rounded,
      budget: 100.0,
      spent: 0.0,
      color: const Color(0xFF94A3B8),
      categoryType: 'EXPENSE',
      isEssential: true,
      isDefault: false,
    ),

    // 5 Default Income Categories
    AppCategory(
      id: 'salary',
      name: 'Salary / Wage',
      icon: Icons.payments_rounded,
      budget: 0.0,
      spent: 0.0,
      color: AppTheme.emeraldGreen,
      categoryType: 'INCOME',
      isEssential: true,
      isDefault: true,
    ),
    AppCategory(
      id: 'freelance',
      name: 'Freelance / Side Hustle',
      icon: Icons.work_rounded,
      budget: 0.0,
      spent: 0.0,
      color: AppTheme.wealthGreen,
      categoryType: 'INCOME',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'investment',
      name: 'Investments & Dividends',
      icon: Icons.trending_up_rounded,
      budget: 0.0,
      spent: 0.0,
      color: AppTheme.neonBlue,
      categoryType: 'INCOME',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'gifts',
      name: 'Gifts & Grants',
      icon: Icons.card_giftcard_rounded,
      budget: 0.0,
      spent: 0.0,
      color: const Color(0xFFEC4899),
      categoryType: 'INCOME',
      isEssential: true,
      isDefault: false,
    ),
    AppCategory(
      id: 'other_income',
      name: 'Other Income',
      icon: Icons.savings_rounded,
      budget: 0.0,
      spent: 0.0,
      color: const Color(0xFF6366F1),
      categoryType: 'INCOME',
      isEssential: true,
      isDefault: false,
    ),
  ];

  Future<void> loadCategories() async {
    final list = await DbHelper.getCategories();
    if (list.isEmpty) {
      for (var cat in _initialCategories) {
        await DbHelper.insertCategory(cat.toMap());
      }
      state = _initialCategories;
    } else {
      state = list.map((item) => AppCategory.fromMap(item)).toList();
    }
  }

  Future<void> addCategory({
    required String name,
    required IconData icon,
    required double budget,
    required Color color,
    required String categoryType,
    String? parentId,
    bool isEssential = true,
    bool isDefault = false,
  }) async {
    final newId = DateTime.now().millisecondsSinceEpoch.toString();

    // If marked default, clear existing default for same category type
    if (isDefault) {
      await DbHelper.clearDefaultCategory(categoryType);
      state = state.map((c) {
        if (c.categoryType == categoryType && c.isDefault) {
          return c.copyWith(isDefault: false);
        }
        return c;
      }).toList();
    }

    final newCategory = AppCategory(
      id: newId,
      name: name,
      icon: icon,
      budget: budget,
      spent: 0.0,
      color: color,
      categoryType: categoryType,
      parentId: parentId,
      isEssential: isEssential,
      isDefault: isDefault,
    );

    await DbHelper.insertCategory(newCategory.toMap());
    state = [...state, newCategory];
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    required IconData icon,
    required double budget,
    required Color color,
    required String categoryType,
    String? parentId,
    required bool isEssential,
    required bool isDefault,
  }) async {
    final existingIndex = state.indexWhere((c) => c.id == id);
    if (existingIndex == -1) return;

    if (isDefault) {
      await DbHelper.clearDefaultCategory(categoryType);
    }

    final updated = state[existingIndex].copyWith(
      name: name,
      icon: icon,
      budget: budget,
      color: color,
      categoryType: categoryType,
      parentId: parentId,
      isEssential: isEssential,
      isDefault: isDefault,
    );

    await DbHelper.updateCategory(id, updated.toMap());

    state = state.map((c) {
      if (c.id == id) {
        return updated;
      }
      if (isDefault && c.categoryType == categoryType && c.isDefault) {
        return c.copyWith(isDefault: false);
      }
      return c;
    }).toList();
  }

  Future<void> setDefaultCategory(String id, String categoryType) async {
    await DbHelper.clearDefaultCategory(categoryType);
    await DbHelper.updateCategory(id, {'is_default': 1});

    state = state.map((c) {
      if (c.id == id) {
        return c.copyWith(isDefault: true);
      }
      if (c.categoryType == categoryType && c.isDefault) {
        return c.copyWith(isDefault: false);
      }
      return c;
    }).toList();
  }

  Future<void> deleteCategory(String id) async {
    await DbHelper.deleteCategory(id);
    state = state.where((cat) => cat.id != id).toList();
  }

  void refreshFromDatabase(List<AppCategory> loadedCategories) {
    state = loadedCategories;
  }
}

final categoriesProvider = StateNotifierProvider<CategoriesNotifier, List<AppCategory>>((ref) {
  return CategoriesNotifier();
});
