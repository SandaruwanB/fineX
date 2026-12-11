import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/responsive_layout.dart';
import '../../auth/auth_provider.dart';

// Restrained Neo-Minimalist Palette
const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF8F9FA);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmerald = Color(0xFF10B981);

/// Riverpod-wired entry point used by [routerProvider].
class OnboardingPage extends ConsumerWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OnboardingScreen(
      onComplete: () => ref.read(authProvider.notifier).completeOnboarding(),
    );
  }
}

/// Self-contained, tactile 3-slide onboarding experience for fineX.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({
    super.key,
    required this.onComplete,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = <_SlideCopy>[
    _SlideCopy(
      headline: 'Your money. Your device.\nZero servers.',
      subtext:
          'Bank-grade local encryption keeps your net worth completely private and offline.',
    ),
    _SlideCopy(
      headline: 'Log expenses at the\nspeed of thought.',
      subtext:
          'No bank-linking headaches. Clean, manual control with instant visual clarity.',
    ),
    _SlideCopy(
      headline: 'Built for clarity.\nFree forever.',
      subtext:
          'Track loans, manage multi-currency accounts, and back up your encrypted vault anytime.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNext() {
    if (_currentPage < _slides.length - 1) {
      HapticFeedback.lightImpact();
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.fastOutSlowIn,
      );
    } else {
      HapticFeedback.mediumImpact();
      widget.onComplete();
    }
  }

  void _onSkip() {
    HapticFeedback.lightImpact();
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? _kDarkBg : _kLightBg;
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final isLastSlide = _currentPage == _slides.length - 1;
    final copy = _slides[_currentPage];

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: ResponsiveCenter(
          maxWidth: AppBreakpoints.maxFormWidth,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompactHeight = constraints.maxHeight < 660;

              return Column(
                children: [
                  // Minimalist Top Bar (Skip aligned top-right, hidden on Slide 3)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: SizedBox(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AnimatedOpacity(
                            opacity: isLastSlide ? 0.0 : 1.0,
                            duration: const Duration(milliseconds: 220),
                            child: IgnorePointer(
                              ignoring: isLastSlide,
                              child: TextButton(
                                onPressed: _onSkip,
                                style: TextButton.styleFrom(
                                  foregroundColor: textMuted,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  minimumSize: const Size(48, 36),
                                ),
                                child: const Text(
                                  'Skip',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Center Stage (60% height): Interactive Native Showcase
                  Expanded(
                    flex: 6,
                    child: PageView(
                      controller: _pageController,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: (index) {
                        HapticFeedback.lightImpact();
                        setState(() => _currentPage = index);
                      },
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Center(
                            child: _VaultPreviewCard(isDark: isDark),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Center(
                            child: _InteractiveBudgetRing(
                              isDark: isDark,
                              isCompact: isCompactHeight,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Center(
                            child: _FeatureBentoGrid(
                              isDark: isDark,
                              isActive: _currentPage == 2,
                              isCompact: isCompactHeight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bottom Copy & Controls (40% height)
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        isCompactHeight ? 8 : 14,
                        24,
                        isCompactHeight ? 14 : 24,
                      ),
                      child: Column(
                        children: [
                          // Headline + Subtext with smooth crossfade
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              switchInCurve: Curves.fastOutSlowIn,
                              switchOutCurve: Curves.easeIn,
                              transitionBuilder: (child, anim) => FadeTransition(
                                opacity: anim,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.06),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: child,
                                ),
                              ),
                              child: Column(
                                key: ValueKey(_currentPage),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    copy.headline,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isCompactHeight ? 22 : 26,
                                      fontWeight: FontWeight.w800,
                                      height: 1.18,
                                      letterSpacing: -0.7,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    copy.subtext,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isCompactHeight ? 13 : 14,
                                      height: 1.45,
                                      fontWeight: FontWeight.w400,
                                      color: textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Morphing Pill Page Indicator
                          _MorphingPageIndicator(
                            count: _slides.length,
                            activeIndex: _currentPage,
                            isDark: isDark,
                          ),
                          SizedBox(height: isCompactHeight ? 14 : 22),

                          // Full-width Primary CTA Button (54px height, 16px radius)
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: _onNext,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isLastSlide
                                    ? _kEmerald
                                    : (isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A)),
                                foregroundColor: isLastSlide
                                    ? Colors.white
                                    : (isDark ? const Color(0xFF0B0D10) : Colors.white),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                transitionBuilder: (child, anim) => FadeTransition(
                                  opacity: anim,
                                  child: ScaleTransition(
                                    scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                                    child: child,
                                  ),
                                ),
                                child: Text(
                                  isLastSlide ? 'Initialize My Vault →' : 'Continue',
                                  key: ValueKey(isLastSlide),
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SlideCopy {
  final String headline;
  final String subtext;

  const _SlideCopy({required this.headline, required this.subtext});
}

// =============================================================================
// MORPHING PILL PAGE INDICATOR
// =============================================================================

class _MorphingPageIndicator extends StatelessWidget {
  final int count;
  final int activeIndex;
  final bool isDark;

  const _MorphingPageIndicator({
    required this.count,
    required this.activeIndex,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final inactiveColor = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.black.withValues(alpha: 0.14);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutBack,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 24 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? _kEmerald : inactiveColor,
            borderRadius: BorderRadius.circular(99),
          ),
        );
      }),
    );
  }
}

// =============================================================================
// SLIDE 1: THE ENCRYPTED VAULT CARD
// =============================================================================

class _VaultPreviewCard extends StatefulWidget {
  final bool isDark;

  const _VaultPreviewCard({required this.isDark});

  @override
  State<_VaultPreviewCard> createState() => _VaultPreviewCardState();
}

class _VaultPreviewCardState extends State<_VaultPreviewCard>
    with SingleTickerProviderStateMixin {
  bool _isDecrypted = false;
  bool _hasUserInteracted = false;
  Timer? _pulseTimer;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _pulseScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.035).chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.035, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 50,
      ),
    ]).animate(_pulseController);

    // Subtle auto-demo pulse after 1.2s if untouched
    _pulseTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted && !_hasUserInteracted) {
        _pulseController.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _toggleDecrypt() {
    HapticFeedback.mediumImpact();
    setState(() {
      _hasUserInteracted = true;
      _isDecrypted = !_isDecrypted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = _isDecrypted
        ? _kEmerald.withValues(alpha: isDark ? 0.45 : 0.55)
        : (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.08));
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    return ScaleTransition(
      scale: _pulseScale,
      child: GestureDetector(
        onTap: _toggleDecrypt,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.fastOutSlowIn,
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: borderColor, width: 1),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF191D26),
                      _kDarkCard,
                      const Color(0xFF101319),
                    ]
                  : [
                      _kLightCard,
                      const Color(0xFFF3F5F7),
                    ],
            ),
            boxShadow: [
              BoxShadow(
                color: _isDecrypted
                    ? _kEmerald.withValues(alpha: isDark ? 0.14 : 0.12)
                    : Colors.black.withValues(alpha: isDark ? 0.40 : 0.06),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card Header: Titanium Chip + Interactive Decrypt Toggle Pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 22,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.18)
                                : Colors.black.withValues(alpha: 0.14),
                            width: 1,
                          ),
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.03),
                        ),
                        child: Center(
                          child: Container(
                            width: 14,
                            height: 10,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : Colors.black.withValues(alpha: 0.18),
                                width: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'fineX VAULT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.fastOutSlowIn,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _isDecrypted
                          ? _kEmerald.withValues(alpha: 0.14)
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.07)
                              : Colors.black.withValues(alpha: 0.05)),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: _isDecrypted
                            ? _kEmerald.withValues(alpha: 0.4)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.black.withValues(alpha: 0.08)),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isDecrypted
                              ? Icons.lock_open_rounded
                              : Icons.lock_outline_rounded,
                          size: 13,
                          color: _isDecrypted ? _kEmerald : textPrimary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _isDecrypted ? 'Decrypted' : 'Tap to Decrypt',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _isDecrypted ? _kEmerald : textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 26),

              // Net Worth Label
              Text(
                'TOTAL NET WORTH',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 6),

              // Masked / Decrypted Balance with AnimatedSwitcher + Blur Transition
              SizedBox(
                height: 44,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: AnimatedBuilder(
                          animation: animation,
                          builder: (context, inner) {
                            final blur = (1.0 - animation.value) * 6.0;
                            if (blur < 0.05) return inner!;
                            return ImageFiltered(
                              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                              child: inner,
                            );
                          },
                          child: child,
                        ),
                      );
                    },
                    child: _isDecrypted
                        ? FittedBox(
                            key: const ValueKey('decrypted'),
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '1,450,800.00',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.0,
                                color: textPrimary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          )
                        : Text(
                            '••••••',
                            key: const ValueKey('masked'),
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 5.0,
                              color: textMuted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Hairline divider
              Container(
                height: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
              ),

              const SizedBox(height: 14),

              // Status Badge Row
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: Row(
                  key: ValueKey(_isDecrypted),
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isDecrypted ? _kEmerald : textMuted.withValues(alpha: 0.6),
                        boxShadow: _isDecrypted
                            ? [
                                BoxShadow(
                                  color: _kEmerald.withValues(alpha: 0.65),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isDecrypted
                            ? 'AES-256 Local Vault • Zero Cloud'
                            : 'Encrypted at Rest • Hardware Key',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _isDecrypted ? _kEmerald : textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SLIDE 2: LIVE TAP-TO-LOG SIMULATOR
// =============================================================================

class _InteractiveBudgetRing extends StatefulWidget {
  final bool isDark;
  final bool isCompact;

  const _InteractiveBudgetRing({
    required this.isDark,
    required this.isCompact,
  });

  @override
  State<_InteractiveBudgetRing> createState() => _InteractiveBudgetRingState();
}

class _InteractiveBudgetRingState extends State<_InteractiveBudgetRing> {
  static const double _initialBudget = 85000;
  static const _expenses = <_DemoExpense>[
    _DemoExpense(id: 'coffee', emoji: '☕', label: 'Coffee', amount: 450),
    _DemoExpense(id: 'fuel', emoji: '⛽', label: 'Fuel', amount: 3500),
    _DemoExpense(id: 'groceries', emoji: '🛒', label: 'Groceries', amount: 2200),
  ];

  final Set<String> _loggedIds = <String>{};

  double get _spent => _expenses
      .where((e) => _loggedIds.contains(e.id))
      .fold<double>(0, (sum, e) => sum + e.amount);

  double get _remaining => (_initialBudget - _spent).clamp(0, _initialBudget);

  void _toggleExpense(String id) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_loggedIds.contains(id)) {
        _loggedIds.remove(id);
      } else {
        _loggedIds.add(id);
      }
    });
  }

  String _formatWhole(double value) {
    final str = value.round().toString();
    final buf = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final posFromRight = str.length - i;
      buf.write(str[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write(',');
      }
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final ringSize = widget.isCompact ? 148.0 : 176.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: widget.isCompact ? 16 : 22,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Circular Progress Ring with Animated Tabular Remaining Figure
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _remaining),
            duration: const Duration(milliseconds: 420),
            curve: Curves.fastOutSlowIn,
            builder: (context, animatedRemaining, _) {
              final animatedProgress = (animatedRemaining / _initialBudget).clamp(0.0, 1.0);
              return SizedBox(
                width: ringSize,
                height: ringSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: Size(ringSize, ringSize),
                      painter: _BudgetRingPainter(
                        progress: animatedProgress,
                        trackColor: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.07),
                        activeColor: _kEmerald,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Monthly Budget',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatWhole(animatedRemaining),
                          style: TextStyle(
                            fontSize: widget.isCompact ? 24 : 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _spent > 0 ? '-${_formatWhole(_spent)} logged' : 'remaining',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _spent > 0 ? _kEmerald : textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),

          SizedBox(height: widget.isCompact ? 12 : 18),

          // Subtle micro-label
          Text(
            _loggedIds.isEmpty ? 'Try tapping an expense' : 'Tap again to undo',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textMuted,
            ),
          ),

          const SizedBox(height: 10),

          // 3 Tactile Expense Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: _expenses.map((expense) {
              final isSelected = _loggedIds.contains(expense.id);
              return GestureDetector(
                onTap: () => _toggleExpense(expense.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _kEmerald.withValues(alpha: isDark ? 0.16 : 0.11)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.04)
                            : const Color(0xFFF3F4F6)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? _kEmerald.withValues(alpha: 0.65)
                          : borderColor,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: _kEmerald,
                        ),
                        const SizedBox(width: 5),
                      ] else ...[
                        Text(expense.emoji, style: const TextStyle(fontSize: 13)),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        '${expense.label} (-${_formatWhole(expense.amount)})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? _kEmerald : textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _DemoExpense {
  final String id;
  final String emoji;
  final String label;
  final double amount;

  const _DemoExpense({
    required this.id,
    required this.emoji,
    required this.label,
    required this.amount,
  });
}

class _BudgetRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color activeColor;

  _BudgetRingPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 10.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    final sweepAngle = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BudgetRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.activeColor != activeColor;
  }
}

// =============================================================================
// SLIDE 3: TACTILE BENTO GRID
// =============================================================================

class _FeatureBentoGrid extends StatelessWidget {
  final bool isDark;
  final bool isActive;
  final bool isCompact;

  const _FeatureBentoGrid({
    required this.isDark,
    required this.isActive,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final cardPadding = isCompact ? 14.0 : 18.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Row 1: Top Wide Card — Smart Loan & Interest Engine
        _StaggeredReveal(
          isActive: isActive,
          delayMs: 40,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(cardPadding),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Smart Loan & Interest Engine',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    Icon(
                      Icons.account_balance_rounded,
                      size: 16,
                      color: textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '12.5% APR • Amortization Ready',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _kEmerald,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 14),

                // Mini Horizontal Stacked Bar (Principal vs Interest)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 76,
                          child: Container(color: _kEmerald),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          flex: 24,
                          child: Container(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.20)
                                : Colors.black.withValues(alpha: 0.16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: _kEmerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Principal 76%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.28)
                                : Colors.black.withValues(alpha: 0.24),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Interest 24%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Row 2: Two Asymmetric Bottom Bento Cards
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bottom-Left: 100% Free Forever
              Expanded(
                flex: 11,
                child: _StaggeredReveal(
                  isActive: isActive,
                  delayMs: 130,
                  child: Container(
                    padding: EdgeInsets.all(cardPadding),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _kEmerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '100% FREE',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: _kEmerald,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '\$0 / Forever',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.6,
                                  color: textPrimary,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'No Ads. No Subscriptions.',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Bottom-Right: Encrypted Backups
              Expanded(
                flex: 10,
                child: _StaggeredReveal(
                  isActive: isActive,
                  delayMs: 220,
                  child: Container(
                    padding: EdgeInsets.all(cardPadding),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Minimalist Shield + Folder Construct
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: Stack(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : Colors.black.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: borderColor, width: 1),
                                ),
                                child: Icon(
                                  Icons.folder_outlined,
                                  size: 18,
                                  color: textPrimary,
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: cardColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _kEmerald, width: 1),
                                  ),
                                  child: const Icon(
                                    Icons.shield_rounded,
                                    size: 10,
                                    color: _kEmerald,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Encrypted Backups',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : Colors.black.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: borderColor, width: 0.8),
                              ),
                              child: Text(
                                'Local & Drive Restore',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Subtle staggered entrance animation for Bento Grid cards when Slide 3 becomes active.
class _StaggeredReveal extends StatefulWidget {
  final bool isActive;
  final int delayMs;
  final Widget child;

  const _StaggeredReveal({
    required this.isActive,
    required this.delayMs,
    required this.child,
  });

  @override
  State<_StaggeredReveal> createState() => _StaggeredRevealState();
}

class _StaggeredRevealState extends State<_StaggeredReveal> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      _trigger();
    }
  }

  @override
  void didUpdateWidget(covariant _StaggeredReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _trigger();
    }
  }

  void _trigger() {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: widget.delayMs), () {
      if (mounted) {
        setState(() => _visible = true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 340),
      curve: Curves.fastOutSlowIn,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.12),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
