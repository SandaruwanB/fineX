import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SplashPage extends StatelessWidget {
    const SplashPage({super.key});

    @override
    Widget build(BuildContext context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Scaffold(
            body: Container(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [AppTheme.darkBg, const Color(0xFF111827)]
                            : [AppTheme.lightBg, const Color(0xFFE2E8F0)],
                    ),
                ),
                child: Center(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF101726) : Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                                    ),
                                    boxShadow: [
                                        BoxShadow(
                                            color: AppTheme.wealthGreen.withValues(alpha: isDark ? 0.25 : 0.15),
                                            blurRadius: 28,
                                            offset: const Offset(0, 10),
                                        )
                                    ],
                                ),
                                padding: const EdgeInsets.all(14.0),
                                child: Image.asset(
                                    'finex logo.png',
                                    fit: BoxFit.contain,
                                ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                                'fineX',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontSize: 36,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.5,
                                    foreground: Paint()
                                    ..shader = const LinearGradient(
                                        colors: [AppTheme.emeraldGreen, AppTheme.neonBlue],
                                    ).createShader(const Rect.fromLTWH(0.0, 0.0, 200.0, 70.0)),
                                ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                                'Smart Financial Management',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 14,
                                    letterSpacing: 0.5,
                                ),
                            ),
                            const SizedBox(height: 48),
                            const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      AppTheme.emeraldGreen,
                                    ),
                                ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}
