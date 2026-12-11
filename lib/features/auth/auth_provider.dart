import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/preference_service.dart';
import '../../core/services/secure_storage_service.dart';
import '../../core/services/db_helper.dart';

class AuthState {
  final bool isOnboardingCompleted;
  final bool isPinSetup;
  final bool isPinSkipped;
  final bool isBiometricsEnabled;
  final bool isAuthenticated;
  final bool isLoading;

  AuthState({
    required this.isOnboardingCompleted,
    required this.isPinSetup,
    required this.isPinSkipped,
    required this.isBiometricsEnabled,
    required this.isAuthenticated,
    required this.isLoading,
  });

  AuthState.initial()
    : isOnboardingCompleted = false,
      isPinSetup = false,
      isPinSkipped = false,
      isBiometricsEnabled = false,
      isAuthenticated = false,
      isLoading = true;

  AuthState copyWith({
    bool? isOnboardingCompleted,
    bool? isPinSetup,
    bool? isPinSkipped,
    bool? isBiometricsEnabled,
    bool? isAuthenticated,
    bool? isLoading,
  }) {
    return AuthState(
      isOnboardingCompleted:
          isOnboardingCompleted ?? this.isOnboardingCompleted,
      isPinSetup: isPinSetup ?? this.isPinSetup,
      isPinSkipped: isPinSkipped ?? this.isPinSkipped,
      isBiometricsEnabled: isBiometricsEnabled ?? this.isBiometricsEnabled,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final PreferenceService _preferenceService;
  final SecureStorageService _secureStorageService;

  AuthNotifier(this._preferenceService, this._secureStorageService)
    : super(AuthState.initial()) {
    init();
  }

  Future<void> init() async {
    final onboardingCompleted = _preferenceService.isOnboardingCompleted;
    final pinSetup = await _secureStorageService.hasPin();
    final pinSkipped = _preferenceService.isPinSkipped;
    final biometricsEnabled = _preferenceService.isBiometricsEnabled;

    // Users who chose to skip PIN enter the app unlocked automatically
    final autoUnlocked = !pinSetup && pinSkipped;

    state = AuthState(
      isOnboardingCompleted: onboardingCompleted,
      isPinSetup: pinSetup,
      isPinSkipped: pinSkipped,
      isBiometricsEnabled: biometricsEnabled,
      isAuthenticated: autoUnlocked,
      isLoading: false,
    );
  }

  Future<void> completeOnboarding() async {
    await _preferenceService.setOnboardingCompleted(true);
    state = state.copyWith(isOnboardingCompleted: true);
  }

  Future<void> skipPinSetup() async {
    await _preferenceService.setPinSkipped(true);
    state = state.copyWith(
      isPinSkipped: true,
      isAuthenticated: true,
    );
  }

  Future<void> savePin(String pin) async {
    await _secureStorageService.savePin(pin);
    await _preferenceService.setPinSkipped(false);
    state = state.copyWith(
      isPinSetup: true,
      isPinSkipped: false,
    );
  }

  Future<void> setBiometricsEnabled(bool enabled) async {
    await _preferenceService.setBiometricsEnabled(enabled);
    state = state.copyWith(isBiometricsEnabled: enabled);
  }

  void authenticateSession(bool authenticated) {
    if (state.isAuthenticated != authenticated) {
      state = state.copyWith(isAuthenticated: authenticated);
    }
  }

  Future<bool> checkCurrentPin(String enteredPin) async {
    final savedPin = await _secureStorageService.getPin();
    return savedPin != null && savedPin == enteredPin;
  }

  Future<bool> verifyPin(String enteredPin) async {
    final savedPin = await _secureStorageService.getPin();
    if (savedPin != null && savedPin == enteredPin) {
      if (!state.isAuthenticated) {
        authenticateSession(true);
      }
      return true;
    }
    return false;
  }

  Future<void> logout() async {
    if (state.isPinSetup && state.isAuthenticated) {
      state = state.copyWith(isAuthenticated: false);
    }
  }

  Future<void> resetAll() async {
    await _preferenceService.clear();
    await _secureStorageService.deletePin();
    await DbHelper.clearAllTables();
    state = AuthState(
      isOnboardingCompleted: false,
      isPinSetup: false,
      isPinSkipped: false,
      isBiometricsEnabled: false,
      isAuthenticated: false,
      isLoading: false,
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final preferenceService = ref.watch(preferenceServiceProvider);
  final secureStorageService = ref.watch(secureStorageServiceProvider);
  return AuthNotifier(preferenceService, secureStorageService);
});
