import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_provider.dart';
import '../../features/auth/presentation/biometrics_setup_page.dart';
import '../../features/auth/presentation/lock_page.dart';
import '../../features/auth/presentation/pin_setup_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/onboarding/presentation/onboarding_page.dart';
import '../widgets/odoo_launcher_shell.dart';
import '../widgets/splash_page.dart';

import '../../features/accounts/presentation/accounts_page.dart';
import '../../features/categories/presentation/categories_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/analytics/presentation/analytics_page.dart';
import '../../features/transactions/presentation/transactions_history_page.dart';
import '../../features/scheduled_payments/presentation/scheduled_payments_page.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(
      authProvider,
      (previous, next) => notifyListeners(),
    );
  }

  String? redirect(BuildContext context, GoRouterState state) {
    final authState = _ref.read(authProvider);

    if (authState.isLoading) {
      return '/splash';
    }

    final isOnboarding = state.matchedLocation == '/onboarding';
    final isPinSetup = state.matchedLocation == '/pin-setup';
    final isBiometricsSetup = state.matchedLocation == '/biometrics-setup';
    final isLock = state.matchedLocation == '/lock';
    final isSplash = state.matchedLocation == '/splash';

    if (!authState.isOnboardingCompleted) {
      return isOnboarding ? null : '/onboarding';
    }

    if (!authState.isPinSetup && !authState.isPinSkipped) {
      return (isPinSetup || isBiometricsSetup) ? null : '/pin-setup';
    }

    if (authState.isPinSetup && !authState.isAuthenticated) {
      return isLock ? null : '/lock';
    }

    // Allow explicitly visiting /pin-setup?from=settings when user previously skipped PIN
    if (isPinSetup &&
        !authState.isPinSetup &&
        state.uri.queryParameters['from'] == 'settings') {
      return null;
    }

    if (isOnboarding || isPinSetup || isLock || isSplash) {
      return '/dashboard';
    }

    return null;
  }
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

CustomTransitionPage<void> _buildFadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 160),
    reverseTransitionDuration: const Duration(milliseconds: 140),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      );
    },
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: '/pin-setup',
        builder: (context, state) => const PinSetupPage(),
      ),
      GoRoute(
        path: '/biometrics-setup',
        builder: (context, state) => const BiometricsSetupPage(),
      ),
      GoRoute(path: '/lock', builder: (context, state) => const LockPage()),
      ShellRoute(
        builder: (context, state, child) => FineXShell(
          activeRoute: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => _buildFadePage(state, const DashboardPage()),
          ),
          GoRoute(
            path: '/accounts',
            pageBuilder: (context, state) => _buildFadePage(state, const AccountsPage()),
          ),
          GoRoute(
            path: '/categories',
            pageBuilder: (context, state) => _buildFadePage(state, const CategoriesPage()),
          ),
          GoRoute(
            path: '/analytics',
            pageBuilder: (context, state) => _buildFadePage(state, const AnalyticsPage()),
          ),
          GoRoute(
            path: '/transactions',
            pageBuilder: (context, state) => _buildFadePage(state, const TransactionsHistoryPage()),
          ),
          GoRoute(
            path: '/tax',
            pageBuilder: (context, state) => _buildFadePage(state, const TransactionsHistoryPage()),
          ),
          GoRoute(
            path: '/schedules',
            pageBuilder: (context, state) => _buildFadePage(state, const ScheduledPaymentsPage()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => _buildFadePage(state, const SettingsPage()),
          ),
        ],
      ),
    ],
  );
});
