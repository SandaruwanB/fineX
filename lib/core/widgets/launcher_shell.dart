import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_icons.dart';
import '../services/preference_service.dart';
import '../theme/theme_provider.dart';
import 'app_components.dart';
import 'responsive_layout.dart';
import '../../features/transactions/presentation/add_transaction_modal.dart';
import '../../features/transactions/presentation/fast_log_modal.dart';

const _kSheetDark = Color(0xFF14171D);
const _kEmerald = Color(0xFF10B981);

/// Persistent single-canvas shell that hosts the active module screen,
/// intercepts system back gestures cleanly across ShellRoute tabs, and
/// suspends the zero-jank Frosted Acrylic [FloatingLauncherDock] 16px above
/// the Android/iOS bottom safe area.
class FineXShell extends StatefulWidget {
  final String activeRoute;
  final Widget child;

  const FineXShell({
    super.key,
    required this.activeRoute,
    required this.child,
  });

  @override
  State<FineXShell> createState() => _FineXShellState();
}

class _FineXShellState extends State<FineXShell> {
  final List<String> _routeHistory = [];
  DateTime? _lastBackPressTime;
  bool _isNavigatingBack = false;

  @override
  void didUpdateWidget(covariant FineXShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeRoute != widget.activeRoute) {
      if (_isNavigatingBack) {
        _isNavigatingBack = false;
      } else {
        if (_routeHistory.isEmpty || _routeHistory.last != oldWidget.activeRoute) {
          _routeHistory.add(oldWidget.activeRoute);
          if (_routeHistory.length > 20) {
            _routeHistory.removeAt(0);
          }
        }
      }
      if (widget.activeRoute == '/dashboard') {
        _routeHistory.clear();
      }
    }
  }

  void _handleSystemBack() {
    if (widget.activeRoute != '/dashboard') {
      final target = _routeHistory.isNotEmpty
          ? _routeHistory.removeLast()
          : '/dashboard';
      _isNavigatingBack = true;
      context.go(target);
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit fineX'),
            duration: Duration(seconds: 2),
          ),
        );
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = AppBreakpoints.isDesktop(screenWidth);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: isDesktop
          ? Row(
              children: [
                _DesktopSidebar(activeRoute: widget.activeRoute),
                Expanded(child: widget.child),
              ],
            )
          : Stack(
              children: [
                Positioned.fill(child: widget.child),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: bottomInset + 16,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppBreakpoints.maxContentWidth,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _FloatingLauncherDock(
                          activeRoute: widget.activeRoute,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Clean Swiss-minimalist left navigation rail shown automatically on wide
/// desktop windows (>= 960px), replacing the mobile floating dock.
class _DesktopSidebar extends StatelessWidget {
  final String activeRoute;

  const _DesktopSidebar({required this.activeRoute});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sidebarBg =
        isDark ? const Color(0xFF0E1116) : const Color(0xFFFFFFFF);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFDCE3EC);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final emerald = isDark ? _kEmerald : const Color(0xFF059669);

    final navItems = <(String, String, IconData)>[
      ('/dashboard', 'Overview', AppIcons.dashboard),
      ('/analytics', 'Analytics', AppIcons.analytics),
      ('/transactions', 'Transactions', AppIcons.history),
      ('/accounts', 'Accounts', AppIcons.accounts),
      ('/schedules', 'Schedules', AppIcons.schedules),
      ('/categories', 'Categories', AppIcons.categories),
      ('/settings', 'Settings', AppIcons.settings),
    ];

    return Material(
      color: sidebarBg,
      child: Container(
        width: 236,
        decoration: BoxDecoration(
          color: sidebarBg,
          border: Border(right: BorderSide(color: borderColor, width: 1)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Brand Lockup
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'finex logo.png',
                          width: 32,
                          height: 32,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'fineX',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            'Personal Vault',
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
                ),
                const SizedBox(height: 20),

                // Primary Quick Add CTA
                SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      showAppModalSheet<void>(
                        context: context,
                        builder: (_) => const FastLogModal(
                          initialFlow: 'OUTFLOW',
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text(
                      'Add Transaction',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: emerald,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Navigation Items
                Expanded(
                  child: ListView.separated(
                    itemCount: navItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final (route, label, icon) = navItems[index];
                      final isActive = activeRoute == route ||
                          (route == '/transactions' && activeRoute == '/tax');
                      return InkWell(
                        onTap: () {
                          if (activeRoute != route) {
                            HapticFeedback.selectionClick();
                            context.go(route);
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? emerald.withValues(
                                    alpha: isDark ? 0.14 : 0.10,
                                  )
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isActive
                                  ? emerald.withValues(alpha: 0.35)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 19,
                                color: isActive ? emerald : textMuted,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: isActive
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isActive ? textPrimary : textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Footer Status
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.03)
                        : const Color(0xFFF4F6F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: emerald,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'AES-256 Local Vault',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
    showAppModalSheet<void>(
      context: context,
      builder: (_) => _AppLauncherSheet(activeRoute: widget.activeRoute),
    );
  }

  void _openQuickAdd() {
    HapticFeedback.mediumImpact();
    showAppModalSheet<void>(
      context: context,
      builder: (_) => const FastLogModal(initialFlow: 'OUTFLOW'),
    );
  }

  void _openDetailedAdd() {
    HapticFeedback.heavyImpact();
    showAppModalSheet<void>(
      context: context,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE2E8F0);
    final sheetBg = isDark
        ? _kSheetDark.withValues(alpha: 0.90)
        : const Color(0xFFF4F6F9).withValues(alpha: 0.97);
    final sheetTopBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFCBD5E1);

    final modules = <_LauncherModule>[
      _LauncherModule(
        label: 'Overview',
        icon: AppIcons.dashboard,
        isActive: widget.activeRoute == '/dashboard',
        onTap: () => _navigateTo('/dashboard'),
      ),
      _LauncherModule(
        label: 'Transactions',
        icon: AppIcons.history,
        isActive: widget.activeRoute == '/transactions' || widget.activeRoute == '/tax',
        onTap: () => _navigateTo('/transactions'),
      ),
      _LauncherModule(
        label: 'Accounts',
        icon: AppIcons.accounts,
        isActive: widget.activeRoute == '/accounts',
        onTap: () => _navigateTo('/accounts'),
      ),
      _LauncherModule(
        label: 'Schedules',
        icon: AppIcons.schedules,
        isActive: widget.activeRoute == '/schedules',
        onTap: () => _navigateTo('/schedules'),
      ),
      _LauncherModule(
        label: 'Analytics',
        icon: AppIcons.analytics,
        isActive: widget.activeRoute == '/analytics',
        onTap: () => _navigateTo('/analytics'),
      ),
      _LauncherModule(
        label: 'Categories',
        icon: AppIcons.categories,
        isActive: widget.activeRoute == '/categories',
        onTap: () => _navigateTo('/categories'),
      ),
      _LauncherModule(
        label: 'Settings',
        icon: AppIcons.settings,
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
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: sheetTopBorder,
                width: 1,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(22, 12, 22, bottomInset + 22),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              // Minimalist Drag Handle
              const AppSheetHandle(),
              const SizedBox(height: 16),

              // Executive Header Row (Title + Quick Theme Toggle)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'fineX',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Quick Navigation',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(themeProvider.notifier).toggleTheme();
                    },
                    borderRadius: BorderRadius.circular(11),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isDark ? dividerColor : const Color(0xFFDCE3EC),
                          width: 1,
                        ),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                      ),
                      child: Icon(
                        isDark ? AppIcons.lightMode : AppIcons.darkMode,
                        size: 17,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),
              Container(height: 1, color: dividerColor),
              const SizedBox(height: 18),

              // 3-Column Monochrome Executive Squircle Grid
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
                      scale: Tween<double>(begin: 0.92, end: 1.0).animate(anim),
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
      ),
    );
  }
}

class _LauncherModule {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const _LauncherModule({
    required this.label,
    required this.icon,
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
    // Uniform monochrome icon color; deeper emerald in light mode for crisp contrast
    final activeAccent = isDark ? _kEmerald : const Color(0xFF059669);
    final commonIconColor = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF0F172A);
    final tileBg = isActive
        ? (isDark
            ? _kEmerald.withValues(alpha: 0.14)
            : const Color(0xFFECFDF5))
        : (isDark
            ? Colors.white.withValues(alpha: 0.045)
            : Colors.white);
    final tileBorder = isActive
        ? activeAccent.withValues(alpha: isDark ? 0.60 : 0.75)
        : (isDark
            ? Colors.white.withValues(alpha: 0.09)
            : const Color(0xFFDCE3EC));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: module.onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: (isActive ? activeAccent : commonIconColor).withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tileBorder, width: isActive ? 1.4 : 1.0),
                gradient: isActive || !isDark
                    ? null
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.05),
                          Colors.transparent,
                        ],
                      ),
                boxShadow: isDark
                    ? null
                    : [
                        BoxShadow(
                          color: isActive
                              ? activeAccent.withValues(alpha: 0.14)
                              : Colors.black.withValues(alpha: 0.055),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: Icon(
                module.icon,
                size: 24,
                color: isActive ? activeAccent : commonIconColor,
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
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: -0.1,
                color: isActive ? activeAccent : textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
