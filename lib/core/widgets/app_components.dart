import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_theme.dart';

/// Minimalist AppBar back button used on module sub-pages to return to Overview.
class AppBackButton extends StatelessWidget {
  final VoidCallback? onTap;

  const AppBackButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 16.0),
      child: Center(
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            if (onTap != null) {
              onTap!();
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.surfaceSecondary(isDark),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border(isDark)),
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              size: 19,
              color: AppTheme.textPrimary(isDark),
            ),
          ),
        ),
      ),
    );
  }
}

/// Consistent bordered surface card using unified AppTheme tokens.
class AppSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final Color? borderColor;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 20,
    this.onTap,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      side: BorderSide(color: borderColor ?? AppTheme.border(isDark)),
    );

    return Material(
      color: AppTheme.surface(isDark),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(borderRadius),
              child: Padding(
                padding: padding ?? EdgeInsets.zero,
                child: child,
              ),
            )
          : Padding(
              padding: padding ?? EdgeInsets.zero,
              child: child,
            ),
    );
  }
}

/// Consistent soft-tinted icon container for list tiles, rows, and cards.
class AppIconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double padding;
  final double borderRadius;
  final bool isCircle;

  const AppIconBox({
    super.key,
    required this.icon,
    required this.color,
    this.size = 18,
    this.padding = 8,
    this.borderRadius = 10,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(borderRadius),
      ),
      child: Icon(icon, color: color, size: size),
    );
  }
}

/// Unified section header with optional trailing action link.
class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final Color? actionColor;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onActionTap,
    this.actionColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: AppTheme.textPrimary(isDark),
          ),
        ),
        if (actionLabel != null && onActionTap != null)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onActionTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: actionColor ?? AppTheme.accentPrimary(isDark),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Consistent drag handle for modal bottom sheets.
class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.18)
              : const Color(0xFF94A3B8).withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

/// Shows a unified neo-minimalist modal bottom sheet on the root navigator
/// (always above the floating launcher dock) with a consistent dimmed barrier.
Future<T?> showAppModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.52),
    builder: builder,
  );
}

/// Unified neo-minimalist bottom sheet container shared across all modals.
///
/// Guarantees consistent dark/light surfaces, 28px top radius, 1px top hairline
/// border, standard drag handle, max-height cap, and automatic keyboard +
/// bottom system navigation bar safe clearance.
class AppModalSheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxHeightFactor;
  final bool showHandle;
  final bool includeKeyboardInset;

  const AppModalSheet({
    super.key,
    required this.child,
    this.padding,
    this.maxHeightFactor = 0.92,
    this.showHandle = true,
    this.includeKeyboardInset = true,
  });

  static Color surfaceColor(bool isDark) =>
      isDark ? const Color(0xFF14171D) : Colors.white;

  static Color borderColor(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.10)
      : const Color(0xFFDCE3EC);

  static Color secondarySurfaceColor(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.05)
      : const Color(0xFFF4F6F9);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final viewInsetsBottom =
        includeKeyboardInset ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    final viewPaddingBottom = MediaQuery.viewPaddingOf(context).bottom;
    final bottomSafe = viewInsetsBottom > 0
        ? viewInsetsBottom + 16.0
        : viewPaddingBottom + 20.0;

    final resolvedPadding = padding ??
        EdgeInsets.fromLTRB(22, showHandle ? 12 : 20, 22, bottomSafe);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
      ),
      decoration: BoxDecoration(
        color: surfaceColor(isDark),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: borderColor(isDark), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: resolvedPadding,
      child: showHandle
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppSheetHandle(),
                const SizedBox(height: 16),
                Flexible(child: child),
              ],
            )
          : child,
    );
  }
}

/// Unified thumb-friendly action button shared across Accounts, Categories,
/// and Schedules so primary "Add ..." and secondary actions look identical.
class AppActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  const AppActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final cardColor = isDark ? const Color(0xFF14171D) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFDCE3EC);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

    final bg = isPrimary ? emerald.withValues(alpha: 0.13) : cardColor;
    final border = isPrimary ? emerald.withValues(alpha: 0.48) : borderColor;
    final fg = isPrimary ? emerald : textPrimary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
