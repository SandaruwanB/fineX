import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_icons.dart';
import '../theme/app_theme.dart';
import 'responsive_layout.dart';
import '../../features/transactions/presentation/fast_log_modal.dart';
import '../../features/transactions/presentation/add_transaction_modal.dart';

class AppBottomNavBar extends StatelessWidget {
  final String activeRoute;

  const AppBottomNavBar({super.key, required this.activeRoute});

  void _navigate(BuildContext context, String route) {
    if (activeRoute == route) return;
    HapticFeedback.selectionClick();
    context.go(route);
  }

  void _openQuickLog(BuildContext context) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FastLogModal(initialFlow: 'OUTFLOW'),
    );
  }

  void _openDetailedEntry(BuildContext context) {
    HapticFeedback.heavyImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddTransactionModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(isDark),
        border: Border(
          top: BorderSide(
            color: AppTheme.border(isDark),
            width: 0.8,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: 8,
        right: 8,
        top: 8,
        bottom: bottomInset > 0 ? bottomInset + 4 : 10,
      ),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppBreakpoints.maxNavWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
          _NavItem(
            icon: AppIcons.dashboard,
            label: 'Home',
            isActive: activeRoute == '/dashboard',
            isDark: isDark,
            onTap: () => _navigate(context, '/dashboard'),
          ),
          _NavItem(
            icon: AppIcons.accounts,
            label: 'Accounts',
            isActive: activeRoute == '/accounts',
            isDark: isDark,
            onTap: () => _navigate(context, '/accounts'),
          ),
          // Center Quick Log Action Button
          Tooltip(
            message: 'Quick Log (Hold for Detailed / Transfer)',
            child: GestureDetector(
              onTap: () => _openQuickLog(context),
              onLongPress: () => _openDetailedEntry(context),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AppTheme.wealthEmeraldGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.emeraldGreen.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  AppIcons.add,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ),
          ),
          _NavItem(
            icon: AppIcons.analytics,
            label: 'Analytics',
            isActive: activeRoute == '/analytics',
            isDark: isDark,
            onTap: () => _navigate(context, '/analytics'),
          ),
          _NavItem(
            icon: AppIcons.history,
            label: 'History',
            isActive: activeRoute == '/transactions' || activeRoute == '/tax',
            isDark: isDark,
            onTap: () => _navigate(context, '/transactions'),
          ),
        ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = AppTheme.accentPrimary(isDark);
    final inactiveColor = AppTheme.textSecondary(isDark);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: activeColor.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: isActive ? activeColor.withValues(alpha: 0.14) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 21,
                  color: isActive ? activeColor : inactiveColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive ? activeColor : inactiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
