import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../auth_provider.dart';
import '../../../core/services/local_auth_service.dart';

class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key});

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage> with WidgetsBindingObserver {
  String _enteredPin = '';
  String _errorMessage = '';
  bool _isAuthenticating = false;
  DateTime? _lastBackPressTime;
  int _failedAttempts = 0;
  int _lockoutSecondsRemaining = 0;
  Timer? _lockoutTimer;

  static const int _maxAttemptsBeforeLockout = 5;
  static const int _lockoutDurationSeconds = 30;

  @override
  void initState() {
    super.initState();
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

    if (success) {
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
    if (!success) {
      HapticFeedback.heavyImpact();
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
          _errorMessage = 'Incorrect PIN. $remaining attempt${remaining == 1 ? '' : 's'} remaining.';
        });
      }
    } else {
      _failedAttempts = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Press back again to exit fineX',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                  fontWeight: FontWeight.w700,
                ),
              ),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                ),
              ),
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompactHeight = constraints.maxHeight < 640;
            final keySize = isCompactHeight ? 62.0 : 76.0;
            final keyGap = isCompactHeight ? 10.0 : 16.0;

            return ResponsiveScrollView(
              maxWidth: AppBreakpoints.maxFormWidth,
              child: Column(
                children: [
                  const Spacer(flex: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.emeraldGreen.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock_person_rounded,
                            color: AppTheme.emeraldGreen,
                            size: 36,
                          ),
                        ),
                        SizedBox(height: isCompactHeight ? 14 : 24),
                        Text(
                          'Welcome back',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: isCompactHeight ? 24 : 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Unlock your finance vault.',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: isCompactHeight ? 20 : 36),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (index) {
                      final isFilled = index < _enteredPin.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFilled
                              ? AppTheme.emeraldGreen
                              : Theme.of(context).colorScheme.outlineVariant,
                          border: Border.all(
                            color: isFilled
                                ? AppTheme.emeraldGreen
                                : Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                            width: 2,
                          ),
                        ),
                      );
                    }),
                  ),

                  Container(
                    height: 38,
                    alignment: Alignment.center,
                    child: _errorMessage.isNotEmpty
                        ? Text(
                            _errorMessage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.dangerRed,
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        : null,
                  ),
                  const Spacer(flex: 1),

                  Padding(
                    padding: const EdgeInsets.only(bottom: 24, left: 24, right: 24),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [_buildKey('1', keySize), _buildKey('2', keySize), _buildKey('3', keySize)],
                        ),
                        SizedBox(height: keyGap),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [_buildKey('4', keySize), _buildKey('5', keySize), _buildKey('6', keySize)],
                        ),
                        SizedBox(height: keyGap),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [_buildKey('7', keySize), _buildKey('8', keySize), _buildKey('9', keySize)],
                        ),
                        SizedBox(height: keyGap),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            state.isBiometricsEnabled
                                ? _buildActionButton(
                                    icon: Icons.fingerprint_rounded,
                                    size: keySize,
                                    onPressed: _authenticateWithBiometrics,
                                    color: AppTheme.emeraldGreen.withValues(alpha: 0.15),
                                    iconColor: AppTheme.emeraldGreen,
                                  )
                                : SizedBox(width: keySize, height: keySize),
                            _buildKey('0', keySize),
                            _buildActionButton(
                              icon: Icons.backspace_outlined,
                              size: keySize,
                              onPressed: _onBackspace,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ));
  }

  Widget _buildKey(String value, double size) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () => _onKeyPress(value),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.surfaceSecondary(isDark),
          shape: BoxShape.circle,
        ),
        child: Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: size * 0.34,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required double size,
    required VoidCallback onPressed,
    Color? color,
    Color? iconColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBg = isDark
        ? const Color(0xFF0F172A)
        : const Color(0xFFE2E8F0);

    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color ?? defaultBg,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: size * 0.34,
          color: iconColor ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}
