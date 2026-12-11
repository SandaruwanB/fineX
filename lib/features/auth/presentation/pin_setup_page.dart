import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/local_auth_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../auth_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF8F9FA);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmerald = Color(0xFF10B981);

class PinSetupPage extends ConsumerStatefulWidget {
  const PinSetupPage({super.key});

  @override
  ConsumerState<PinSetupPage> createState() => _PinSetupPageState();
}

class _PinSetupPageState extends ConsumerState<PinSetupPage>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  String _confirmPin = '';
  bool _isConfirming = false;
  bool _isBusy = false;
  String _errorMessage = '';

  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onKeyPress(String val) {
    if (_isBusy) return;
    HapticFeedback.lightImpact();

    setState(() {
      _errorMessage = '';
      if (_isConfirming) {
        if (_confirmPin.length < 4) {
          _confirmPin += val;
        }
        if (_confirmPin.length == 4) {
          _verifyAndSave();
        }
      } else {
        if (_pin.length < 4) {
          _pin += val;
        }
        if (_pin.length == 4) {
          _isBusy = true;
          Future.delayed(const Duration(milliseconds: 220), () {
            if (!mounted) return;
            setState(() {
              _isConfirming = true;
              _isBusy = false;
            });
          });
        }
      }
    });
  }

  void _onBackspace() {
    if (_isBusy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = '';
      if (_isConfirming) {
        if (_confirmPin.isNotEmpty) {
          _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
        }
      } else {
        if (_pin.isNotEmpty) {
          _pin = _pin.substring(0, _pin.length - 1);
        }
      }
    });
  }

  void _goBackToStepOne() {
    HapticFeedback.selectionClick();
    setState(() {
      _isConfirming = false;
      _confirmPin = '';
      _pin = '';
      _errorMessage = '';
    });
  }

  Future<void> _onSkip() async {
    HapticFeedback.lightImpact();
    final authState = ref.read(authProvider);
    if (authState.isPinSkipped && context.canPop()) {
      context.pop();
      return;
    }
    await ref.read(authProvider.notifier).skipPinSetup();
  }

  Future<void> _verifyAndSave() async {
    if (_pin == _confirmPin) {
      setState(() => _isBusy = true);
      HapticFeedback.mediumImpact();

      final authNotifier = ref.read(authProvider.notifier);
      await authNotifier.savePin(_pin);

      final localAuth = ref.read(localAuthServiceProvider);
      final hasHardware = await localAuth.isDeviceSupported;
      final canAuth = await localAuth.canAuthenticate;

      if (!mounted) return;
      if (hasHardware && canAuth) {
        context.go('/biometrics-setup');
      } else {
        authNotifier.authenticateSession(true);
        context.go('/dashboard');
      }
    } else {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0);
      setState(() {
        _confirmPin = '';
        _errorMessage = 'Passcodes do not match. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? _kDarkBg : _kLightBg;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    final title = _isConfirming ? 'Confirm Passcode' : 'Create Passcode';
    final subtitle = _isConfirming
        ? 'Enter your 4 digit passcode one more time.'
        : 'Lock your vault with a 4 digit code, or skip to use without a lock.';
    final currentInput = _isConfirming ? _confirmPin : _pin;
    final fromSettings = ref.watch(authProvider).isPinSkipped;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompactHeight = constraints.maxHeight < 660;
            final keySize = isCompactHeight ? 60.0 : 72.0;
            final keyGap = isCompactHeight ? 10.0 : 14.0;

            return ResponsiveScrollView(
              maxWidth: AppBreakpoints.maxFormWidth,
              child: Column(
                children: [
                  // Minimalist Top Navigation Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 68,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _isConfirming
                                  ? IconButton(
                                      onPressed: _goBackToStepOne,
                                      icon: Icon(
                                        Icons.arrow_back_rounded,
                                        size: 20,
                                        color: textPrimary,
                                      ),
                                      tooltip: 'Back',
                                    )
                                  : (fromSettings
                                      ? IconButton(
                                          onPressed: () => context.go('/settings'),
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 20,
                                            color: textMuted,
                                          ),
                                          tooltip: 'Cancel',
                                        )
                                      : const SizedBox.shrink()),
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: borderColor, width: 1),
                                ),
                                child: Text(
                                  _isConfirming ? 'Step 2 of 2' : 'Step 1 of 2',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: textMuted,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 68,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: !fromSettings
                                  ? TextButton(
                                      onPressed: _onSkip,
                                      style: TextButton.styleFrom(
                                        foregroundColor: textMuted,
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                        minimumSize: const Size(48, 36),
                                      ),
                                      child: const Text(
                                        'Skip',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(flex: 1),

                  // Header Icon + Animated Title & Subtitle
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor, width: 1),
                          ),
                          child: Icon(
                            _isConfirming
                                ? Icons.verified_user_outlined
                                : Icons.lock_outline_rounded,
                            color: _kEmerald,
                            size: 24,
                          ),
                        ),
                        SizedBox(height: isCompactHeight ? 14 : 20),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Column(
                            key: ValueKey(_isConfirming),
                            children: [
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: isCompactHeight ? 23 : 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: isCompactHeight ? 20 : 32),

                  // Tactile PIN Indicator Pill with Shake Animation on Mismatch
                  AnimatedBuilder(
                    animation: _shakeController,
                    builder: (context, child) {
                      final offset = math.sin(_shakeController.value * math.pi * 4) *
                          (1.0 - _shakeController.value) *
                          12;
                      return Transform.translate(
                        offset: Offset(offset, 0),
                        child: child,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _errorMessage.isNotEmpty
                              ? AppTheme.dangerRed.withValues(alpha: 0.6)
                              : borderColor,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(4, (index) {
                          final isFilled = index < currentInput.length;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            width: isFilled ? 14 : 12,
                            height: isFilled ? 14 : 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isFilled
                                  ? (_errorMessage.isNotEmpty
                                      ? AppTheme.dangerRed
                                      : _kEmerald)
                                  : Colors.transparent,
                              border: Border.all(
                                color: isFilled
                                    ? (_errorMessage.isNotEmpty
                                        ? AppTheme.dangerRed
                                        : _kEmerald)
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.22)
                                        : Colors.black.withValues(alpha: 0.18)),
                                width: 1.6,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),

                  // Error Feedback Slot
                  SizedBox(
                    height: 36,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: _errorMessage.isNotEmpty ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          _errorMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.dangerRed,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const Spacer(flex: 1),

                  // Tactile Neo-Minimalist Numeric Keypad
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      28,
                      0,
                      28,
                      isCompactHeight ? 14 : 24,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _PinKey(value: '1', size: keySize, isDark: isDark, onTap: () => _onKeyPress('1')),
                            _PinKey(value: '2', size: keySize, isDark: isDark, onTap: () => _onKeyPress('2')),
                            _PinKey(value: '3', size: keySize, isDark: isDark, onTap: () => _onKeyPress('3')),
                          ],
                        ),
                        SizedBox(height: keyGap),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _PinKey(value: '4', size: keySize, isDark: isDark, onTap: () => _onKeyPress('4')),
                            _PinKey(value: '5', size: keySize, isDark: isDark, onTap: () => _onKeyPress('5')),
                            _PinKey(value: '6', size: keySize, isDark: isDark, onTap: () => _onKeyPress('6')),
                          ],
                        ),
                        SizedBox(height: keyGap),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _PinKey(value: '7', size: keySize, isDark: isDark, onTap: () => _onKeyPress('7')),
                            _PinKey(value: '8', size: keySize, isDark: isDark, onTap: () => _onKeyPress('8')),
                            _PinKey(value: '9', size: keySize, isDark: isDark, onTap: () => _onKeyPress('9')),
                          ],
                        ),
                        SizedBox(height: keyGap),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            SizedBox(width: keySize, height: keySize),
                            _PinKey(value: '0', size: keySize, isDark: isDark, onTap: () => _onKeyPress('0')),
                            _PinActionKey(
                              icon: Icons.backspace_outlined,
                              size: keySize,
                              isDark: isDark,
                              onTap: _onBackspace,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (!fromSettings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        'You can enable or change your passcode anytime in Settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PinKey extends StatefulWidget {
  final String value;
  final double size;
  final bool isDark;
  final VoidCallback onTap;

  const _PinKey({
    required this.value,
    required this.size,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_PinKey> createState() => _PinKeyState();
}

class _PinKeyState extends State<_PinKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDark ? _kDarkCard : _kLightCard;
    final border = widget.isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final textColor = widget.isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _pressed
                ? _kEmerald.withValues(alpha: widget.isDark ? 0.16 : 0.10)
                : bg,
            shape: BoxShape.circle,
            border: Border.all(
              color: _pressed ? _kEmerald.withValues(alpha: 0.5) : border,
              width: 1,
            ),
          ),
          child: Text(
            widget.value,
            style: TextStyle(
              fontSize: widget.size * 0.34,
              fontWeight: FontWeight.w700,
              color: textColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _PinActionKey extends StatefulWidget {
  final IconData icon;
  final double size;
  final bool isDark;
  final VoidCallback onTap;

  const _PinActionKey({
    required this.icon,
    required this.size,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_PinActionKey> createState() => _PinActionKeyState();
}

class _PinActionKeyState extends State<_PinActionKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final iconColor = widget.isDark ? const Color(0xFF8B949E) : const Color(0xFF475569);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _pressed
                ? (widget.isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06))
                : Colors.transparent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            widget.icon,
            size: widget.size * 0.32,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
