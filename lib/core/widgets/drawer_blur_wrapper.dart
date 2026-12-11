import 'dart:ui';
import 'package:flutter/material.dart';
import 'responsive_layout.dart';

/// Smoothly blurs the page background content with a luxury frosted glass effect
/// whenever the navigation sidebar (Drawer) is opened, and constrains content
/// width cleanly on tablets and wide windows.
class DrawerBlurWrapper extends StatelessWidget {
  final bool isDrawerOpen;
  final Widget child;
  final double maxBlur;
  final double? maxContentWidth;

  const DrawerBlurWrapper({
    super.key,
    required this.isDrawerOpen,
    required this.child,
    this.maxBlur = 8.0,
    this.maxContentWidth = AppBreakpoints.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    final content = maxContentWidth != null
        ? ResponsiveCenter(maxWidth: maxContentWidth!, child: child)
        : child;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: isDrawerOpen ? maxBlur : 0.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, blurSigma, childWidget) {
        if (blurSigma <= 0.01) {
          return childWidget!;
        }
        return ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: childWidget!,
        );
      },
      child: content,
    );
  }
}
