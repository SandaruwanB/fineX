import 'package:flutter/material.dart';

/// Unified icon registry so navigation, quick actions, and feature headers
/// always use the exact same iconography across the entire app.
class AppIcons {
  AppIcons._();

  // Primary Navigation
  static const IconData dashboard = Icons.grid_view_rounded;
  static const IconData accounts = Icons.account_balance_wallet_rounded;
  static const IconData categories = Icons.category_rounded;
  static const IconData schedules = Icons.schedule_rounded;
  static const IconData analytics = Icons.pie_chart_rounded;
  static const IconData history = Icons.receipt_long_rounded;
  static const IconData settings = Icons.settings_rounded;

  // Transaction Flows
  static const IconData expense = Icons.arrow_upward_rounded;
  static const IconData income = Icons.arrow_downward_rounded;
  static const IconData transfer = Icons.swap_horiz_rounded;

  // Common UI Actions
  static const IconData menu = Icons.menu_rounded;
  static const IconData add = Icons.add_rounded;
  static const IconData delete = Icons.delete_outline_rounded;
  static const IconData lock = Icons.lock_rounded;
  static const IconData privacyVisible = Icons.visibility_rounded;
  static const IconData privacyHidden = Icons.visibility_off_rounded;
  static const IconData darkMode = Icons.dark_mode_rounded;
  static const IconData lightMode = Icons.light_mode_rounded;
}
