import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_icons.dart';
import '../services/backup_service.dart';
import '../services/preference_service.dart';
import '../theme/app_theme.dart';
import 'responsive_layout.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/transactions/presentation/add_transaction_modal.dart';
import '../../features/transactions/presentation/fast_log_modal.dart';

const _kSheetDark = Color(0xFF14171D);
const _kEmerald = Color(0xFF10B981);

/// Persistent single-canvas shell that hosts the active module screen and
/// suspends the zero-jank Frosted Acrylic [FloatingLauncherDock] 16px above
/// the Android/iOS bottom safe area.
class FineXShell extends StatelessWidget {
  final String activeRoute;
  final Widget child;

  const FineXShell({
    super.key,
    required this.activeRoute,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          left: 0,
          right: 0,
          bottom: bottomInset + 16,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppBreakpoints.maxContentWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _FloatingLauncherDock(activeRoute: activeRoute),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Zero-jank Frosted Acrylic floating Modules pill + detached larger circular
/// Quick Add (+) button, ergonomically aligned for right- or left-handed use.
class _FloatingLauncherDock extends ConsumerStatefulWidget {
  final String activeRoute;

  const _FloatingLauncherDock({required this.activeRoute});

  @override
  ConsumerState<_FloatingLauncherDock> createState() => _FloatingLauncherDockState();
}

class _FloatingLauncherDockState extends ConsumerState<_FloatingLauncherDock> {
  bool _isAddPressed = false;
  bool _isMenuPressed = false;

  void _openModulesSheet() {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder: (_) => _AppLauncherSheet(activeRoute: widget.activeRoute),
    );
  }

  void _openQuickAdd() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FastLogModal(initialFlow: 'OUTFLOW'),
    );
  }

  void _openDetailedAdd() {
    HapticFeedback.heavyImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddTransactionModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLeftHanded = ref.watch(leftHandedModeProvider);
    // High-contrast floating pill so Menu pops immediately above scrolling cards
    final pillSurface = isDark
        ? const Color(0xFF1F2736)
        : const Color(0xFF0F172A);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.24)
        : Colors.white.withValues(alpha: 0.14);
    const pillTextColor = Colors.white;

    final modulesPill = GestureDetector(
      onTapDown: (_) => setState(() => _isMenuPressed = true),
      onTapUp: (_) => setState(() => _isMenuPressed = false),
      onTapCancel: () => setState(() => _isMenuPressed = false),
      onTap: _openModulesSheet,
      child: AnimatedScale(
        scale: _isMenuPressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: pillSurface,
            border: Border.all(color: pillBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.72 : 0.28),
                blurRadius: 24,
                spreadRadius: 0,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.14),
                  Colors.transparent,
                ],
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.apps_rounded,
                  size: 20,
                  color: _kEmerald,
                ),
                SizedBox(width: 9),
                Text(
                  'Menu',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: pillTextColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final quickAddButton = Tooltip(
      message: 'Quick Log (Hold for Transfer / Split)',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isAddPressed = true),
        onTapUp: (_) => setState(() => _isAddPressed = false),
        onTapCancel: () => setState(() => _isAddPressed = false),
        onTap: _openQuickAdd,
        onLongPress: _openDetailedAdd,
        child: AnimatedScale(
          scale: _isAddPressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF10B981), Color(0xFF059669)],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.38),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: _kEmerald.withValues(alpha: isDark ? 0.50 : 0.42),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.60 : 0.22),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.add_rounded,
              color: Colors.white,
              size: 31,
            ),
          ),
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: Row(
        mainAxisAlignment:
            isLeftHanded ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: isLeftHanded
            ? [quickAddButton, const SizedBox(width: 6), modulesPill]
            : [modulesPill, const SizedBox(width: 6), quickAddButton],
      ),
    );
  }
}

// =============================================================================
// FROSTED GLASS APP LAUNCHER SHEET
// =============================================================================

class _AppLauncherSheet extends ConsumerStatefulWidget {
  final String activeRoute;

  const _AppLauncherSheet({required this.activeRoute});

  @override
  ConsumerState<_AppLauncherSheet> createState() => _AppLauncherSheetState();
}

class _AppLauncherSheetState extends ConsumerState<_AppLauncherSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _staggerController;

  @override
  void initState() {
    super.initState();
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  void _navigateTo(String route) {
    HapticFeedback.selectionClick();
    Navigator.pop(context);
    if (widget.activeRoute != route) {
      context.go(route);
    }
  }

  Future<void> _handleBackupTap() async {
    HapticFeedback.selectionClick();
    Navigator.pop(context);
    await BackupService.exportBackup(context);
  }

  void _handleSecurityTap() {
    HapticFeedback.selectionClick();
    final authState = ref.read(authProvider);
    Navigator.pop(context);
    if (authState.isPinSetup) {
      ref.read(authProvider.notifier).logout();
    } else {
      context.go('/pin-setup?from=settings');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authState = ref.watch(authProvider);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    final modules = <_LauncherModule>[
      _LauncherModule(
        label: 'Overview',
        icon: AppIcons.dashboard,
        accent: _kEmerald,
        isActive: widget.activeRoute == '/dashboard',
        onTap: () => _navigateTo('/dashboard'),
      ),
      _LauncherModule(
        label: 'Transactions',
        icon: AppIcons.history,
        accent: AppTheme.neonBlue,
        isActive: widget.activeRoute == '/transactions' || widget.activeRoute == '/tax',
        onTap: () => _navigateTo('/transactions'),
      ),
      _LauncherModule(
        label: 'Accounts',
        icon: AppIcons.accounts,
        accent: const Color(0xFF3B82F6),
        isActive: widget.activeRoute == '/accounts',
        onTap: () => _navigateTo('/accounts'),
      ),
      _LauncherModule(
        label: 'Schedules',
        icon: AppIcons.schedules,
        accent: AppTheme.goldAccent,
        isActive: widget.activeRoute == '/schedules',
        onTap: () => _navigateTo('/schedules'),
      ),
      _LauncherModule(
        label: 'Analytics',
        icon: AppIcons.analytics,
        accent: AppTheme.electricIndigo,
        isActive: widget.activeRoute == '/analytics',
        onTap: () => _navigateTo('/analytics'),
      ),
      _LauncherModule(
        label: 'Categories',
        icon: AppIcons.categories,
        accent: AppTheme.purpleAccent,
        isActive: widget.activeRoute == '/categories',
        onTap: () => _navigateTo('/categories'),
      ),
      _LauncherModule(
        label: 'Backup',
        icon: Icons.folder_zip_outlined,
        accent: const Color(0xFF14B8A6),
        isActive: false,
        onTap: _handleBackupTap,
      ),
      _LauncherModule(
        label: authState.isPinSetup ? 'Lock Vault' : 'Security',
        icon: authState.isPinSetup ? Icons.lock_outline_rounded : Icons.shield_outlined,
        accent: AppTheme.copperAccent,
        isActive: false,
        onTap: _handleSecurityTap,
      ),
      _LauncherModule(
        label: 'Settings',
        icon: AppIcons.settings,
        accent: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
        isActive: widget.activeRoute == '/settings',
        onTap: () => _navigateTo('/settings'),
      ),
    ];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? _kSheetDark.withValues(alpha: 0.86)
                : Colors.white.withValues(alpha: 0.90),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(22, 12, 22, bottomInset + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Minimalist Drag Handle
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.20)
                      : Colors.black.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 16),

              // Sheet Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'fineX',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _kEmerald.withValues(alpha: isDark ? 0.14 : 0.10),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: _kEmerald.withValues(alpha: 0.32),
                        width: 0.8,
                      ),
                    ),
                    child: const Text(
                      'Local Vault',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _kEmerald,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // 3-Column Squircle Grid with Staggered Motion
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 14,
                childAspectRatio: 0.96,
                children: List.generate(modules.length, (index) {
                  final module = modules[index];
                  final start = (index * 0.045).clamp(0.0, 0.55);
                  final end = (start + 0.45).clamp(0.0, 1.0);
                  final anim = CurvedAnimation(
                    parent: _staggerController,
                    curve: Interval(start, end, curve: Curves.easeOutCubic),
                  );

                  return FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.90, end: 1.0).animate(anim),
                      child: _LauncherModuleTile(
                        module: module,
                        isDark: isDark,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LauncherModule {
  final String label;
  final IconData icon;
  final Color accent;
  final bool isActive;
  final VoidCallback onTap;

  const _LauncherModule({
    required this.label,
    required this.icon,
    required this.accent,
    required this.isActive,
    required this.onTap,
  });
}

class _LauncherModuleTile extends StatelessWidget {
  final _LauncherModule module;
  final bool isDark;
  final Color textPrimary;
  final Color textMuted;

  const _LauncherModuleTile({
    required this.module,
    required this.isDark,
    required this.textPrimary,
    required this.textMuted,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = module.isActive;
    final tileBg = isActive
        ? _kEmerald.withValues(alpha: isDark ? 0.16 : 0.12)
        : (isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.035));
    final tileBorder = isActive
        ? _kEmerald.withValues(alpha: 0.65)
        : (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.07));

    return GestureDetector(
      onTap: module.onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: tileBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tileBorder, width: isActive ? 1.4 : 1.0),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: _kEmerald.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              module.icon,
              size: 26,
              color: isActive ? _kEmerald : module.accent,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            module.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              color: isActive ? _kEmerald : textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
