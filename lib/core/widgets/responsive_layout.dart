import 'package:flutter/material.dart';

/// Window-size breakpoints following Material 3 adaptive guidelines.
class AppBreakpoints {
  AppBreakpoints._();

  static const double compact = 600.0;
  static const double medium = 840.0;
  static const double desktop = 960.0;

  static const double maxContentWidth = 840.0;
  static const double maxDesktopContentWidth = 1180.0;
  static const double maxFormWidth = 460.0;
  static const double maxNavWidth = 600.0;
  static const double maxSheetWidth = 560.0;

  static bool isWide(double width) => width >= compact;
  static bool isExpanded(double width) => width >= medium;
  static bool isDesktop(double width) => width >= desktop;
}

/// Centers content and constrains maximum width on tablets / wide windows
/// while taking full width on compact phone windows.
class ResponsiveCenter extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.maxContentWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    );

    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    return Center(child: content);
  }
}

/// Overflow-safe scrollable layout that still allows vertical centering and
/// flexible spacing on tall screens, while smoothly scrolling in landscape
/// or compact heights.
class ResponsiveScrollView extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveScrollView({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.maxFormWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: padding != null
                      ? Padding(padding: padding!, child: child)
                      : child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
