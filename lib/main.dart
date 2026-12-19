import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/routing/app_router.dart';
import 'core/services/preference_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/background_scheduler_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/auth_provider.dart';
import 'features/scheduled_payments/scheduled_payments_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Offline-first: load bundled Google Fonts from assets/google_fonts without HTTP requests
  GoogleFonts.config.allowRuntimeFetching = false;

  // Modern Edge-to-Edge system UI (Android 15+ ready)
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  // Pre-initialize SharedPreferences for synchronous provider read
  final sharedPreferences = await SharedPreferences.getInstance();

  // Initialize local notifications (lightweight); background worker is deferred post-frame
  try {
    await NotificationService.initialize();
  } catch (e) {
    debugPrint('Error initializing notification service: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const FineXApp(),
    ),
  );
}

class FineXApp extends ConsumerWidget {
  const FineXApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeProvider);
    final selectedFont = ref.watch(fontFamilyProvider);

    return MaterialApp.router(
      title: 'fineX',
      debugShowCheckedModeBanner: false,

      // Dynamic Theme & Typography settings
      themeMode: themeMode,
      theme: AppTheme.getLightTheme(selectedFont),
      darkTheme: AppTheme.getDarkTheme(selectedFont),

      // Routing configurations
      routerConfig: router,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final clampedScaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.25,
        );
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: clampedScaler),
          child: AppLifecycleObserver(child: child!),
        );
      },
    );
  }
}

class AppLifecycleObserver extends ConsumerStatefulWidget {
  final Widget child;

  const AppLifecycleObserver({super.key, required this.child});

  @override
  ConsumerState<AppLifecycleObserver> createState() => _AppLifecycleObserverState();
}

class _AppLifecycleObserverState extends ConsumerState<AppLifecycleObserver> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BackgroundSchedulerService.initialize();
      ref.read(scheduledPaymentsProvider.notifier).processDuePayments();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      // Auto-check any due payments on app resume
      ref.read(scheduledPaymentsProvider.notifier).processDuePayments();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      final isAutoLockEnabled = ref.read(autoLockProvider);
      final hasPin = ref.read(authProvider).isPinSetup;
      if (isAutoLockEnabled && hasPin) {
        ref.read(authProvider.notifier).logout();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
