import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/local_auth_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../auth_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF8F9FA);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmerald = Color(0xFF10B981);

class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key});

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  String _enteredPin = '';
  String _errorMessage = '';
  bool _isAuthenticating = false;
  DateTime? _lastBackPressTime;
  int _failedAttempts = 0;
  int _lockoutSecondsRemaining = 0;
  Timer? _lockoutTimer;

  late final AnimationController _shakeController;

  static const int _maxAttemptsBeforeLockout = 5;
  static const int _lockoutDurationSeconds = 30;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _autoBiometricAuth();
      }
    });
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _shakeController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _autoBiometricAuth();
    }
  }

  Future<void> _autoBiometricAuth() async {
    if (!mounted) return;
    final state = ref.read(authProvider);
    if (state.isBiometricsEnabled) {
      await _authenticateWithBiometrics();
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    if (_isAuthenticating) return;

    setState(() {
      _isAuthenticating = true;
      _errorMessage = '';
    });

    final localAuth = ref.read(localAuthServiceProvider);
    final success = await localAuth.authenticate(
      localizedReason: 'Authenticate to unlock fineX',
    );

    if (!mounted) return;
    if (success) {
      HapticFeedback.mediumImpact();
      ref.read(authProvider.notifier).authenticateSession(true);
    } else {
      setState(() {
        _isAuthenticating = false;
      });
    }
  }

  void _onKeyPress(String val) {
    if (_lockoutSecondsRemaining > 0) return;
    if (_enteredPin.length >= 4) return;
    HapticFeedback.lightImpact();

    setState(() {
      _errorMessage = '';
      _enteredPin += val;
      if (_enteredPin.length == 4) {
        _verifyPin();
      }
    });
  }

  void _onBackspace() {
    if (_lockoutSecondsRemaining > 0) return;
    if (_enteredPin.isNotEmpty) {
      HapticFeedback.selectionClick();
      setState(() {
        _errorMessage = '';
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      });
    }
  }

  void _startLockout() {
    _lockoutTimer?.cancel();
    setState(() {
      _lockoutSecondsRemaining = _lockoutDurationSeconds;
      _errorMessage = 'Too many attempts. Try again in ${_lockoutSecondsRemaining}s.';
    });
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockoutSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _lockoutSecondsRemaining = 0;
          _failedAttempts = 0;
          _errorMessage = '';
        });
      } else {
        setState(() {
          _lockoutSecondsRemaining--;
          _errorMessage = 'Too many attempts. Try again in ${_lockoutSecondsRemaining}s.';
        });
      }
    });
  }

  Future<void> _verifyPin() async {
    final success = await ref
        .read(authProvider.notifier)
        .verifyPin(_enteredPin);
    if (!mounted) return;
    if (!success) {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0);
      _failedAttempts++;
      if (_failedAttempts >= _maxAttemptsBeforeLockout) {
        setState(() {
          _enteredPin = '';
        });
        _startLockout();
      } else {
        final remaining = _maxAttemptsBeforeLockout - _failedAttempts;
        setState(() {
          _enteredPin = '';
          _errorMessage = 'Incorrect passcode. $remaining attempt${remaining == 1 ? '' : 's'} left.';
        });
      }
    } else {
      HapticFeedback.mediumImpact();
      _failedAttempts = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? _kDarkBg : _kLightBg;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);
    final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted = isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final isLockedOut = _lockoutSecondsRemaining > 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPressTime == null ||
            now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Press back again to exit fineX',
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              backgroundColor: cardColor,
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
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
                    const Spacer(flex: 1),

                    // Minimalist Lock Badge + Copy
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                      child: Column(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isLockedOut
                                    ? AppTheme.dangerRed.withValues(alpha: 0.5)
                                    : borderColor,
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              isLockedOut
                                  ? Icons.timer_outlined
                                  : Icons.lock_outline_rounded,
                              color: isLockedOut ? AppTheme.dangerRed : _kEmerald,
                              size: 24,
                            ),
                          ),
                          SizedBox(height: isCompactHeight ? 14 : 20),
                          Text(
                            'Welcome back',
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
                            'Enter your 4 digit passcode to unlock fineX.',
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

                    SizedBox(height: isCompactHeight ? 20 : 32),

                    // Tactile PIN Indicator Pill with Shake Animation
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
                            final isFilled = index < _enteredPin.length;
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

                    // Error / Lockout Countdown Slot
                    SizedBox(
                      height: 38,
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
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const Spacer(flex: 1),

                    // Tactile Neo-Minimalist Numeric Keypad
                    AnimatedOpacity(
                      opacity: isLockedOut ? 0.45 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          28,
                          0,
                          28,
                          isCompactHeight ? 18 : 28,
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _LockKey(value: '1', size: keySize, isDark: isDark, onTap: () => _onKeyPress('1')),
                                _LockKey(value: '2', size: keySize, isDark: isDark, onTap: () => _onKeyPress('2')),
                                _LockKey(value: '3', size: keySize, isDark: isDark, onTap: () => _onKeyPress('3')),
                              ],
                            ),
                            SizedBox(height: keyGap),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _LockKey(value: '4', size: keySize, isDark: isDark, onTap: () => _onKeyPress('4')),
                                _LockKey(value: '5', size: keySize, isDark: isDark, onTap: () => _onKeyPress('5')),
                                _LockKey(value: '6', size: keySize, isDark: isDark, onTap: () => _onKeyPress('6')),
                              ],
                            ),
                            SizedBox(height: keyGap),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _LockKey(value: '7', size: keySize, isDark: isDark, onTap: () => _onKeyPress('7')),
                                _LockKey(value: '8', size: keySize, isDark: isDark, onTap: () => _onKeyPress('8')),
                                _LockKey(value: '9', size: keySize, isDark: isDark, onTap: () => _onKeyPress('9')),
                              ],
                            ),
                            SizedBox(height: keyGap),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                state.isBiometricsEnabled
                                    ? _LockActionKey(
                                        icon: Icons.fingerprint_rounded,
                                        size: keySize,
                                        isDark: isDark,
                                        accentColor: _kEmerald,
                                        onTap: _authenticateWithBiometrics,
                                      )
                                    : SizedBox(width: keySize, height: keySize),
                                _LockKey(value: '0', size: keySize, isDark: isDark, onTap: () => _onKeyPress('0')),
                                _LockActionKey(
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
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LockKey extends StatefulWidget {
  final String value;
  final double size;
  final bool isDark;
  final VoidCallback onTap;

  const _LockKey({
    required this.value,
    required this.size,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_LockKey> createState() => _LockKeyState();
}

class _LockKeyState extends State<_LockKey> {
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

class _LockActionKey extends StatefulWidget {
  final IconData icon;
  final double size;
  final bool isDark;
  final Color? accentColor;
  final VoidCallback onTap;

  const _LockActionKey({
    required this.icon,
    required this.size,
    required this.isDark,
    this.accentColor,
    required this.onTap,
  });

  @override
  State<_LockActionKey> createState() => _LockActionKeyState();
}

class _LockActionKeyState extends State<_LockActionKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final hasAccent = widget.accentColor != null;
    final iconColor = widget.accentColor ??
        (widget.isDark ? const Color(0xFF8B949E) : const Color(0xFF475569));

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
            color: hasAccent
                ? widget.accentColor!.withValues(alpha: widget.isDark ? 0.14 : 0.10)
                : (_pressed
                    ? (widget.isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.06))
                    : Colors.transparent),
            shape: BoxShape.circle,
            border: hasAccent
                ? Border.all(
                    color: widget.accentColor!.withValues(alpha: 0.35),
                    width: 1,
                  )
                : null,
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
