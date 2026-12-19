import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/currencies.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/services/local_auth_service.dart';
import '../../../core/services/number_format_service.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../auth/auth_provider.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  Future<void> _toggleBiometrics(bool enabled) async {
    final authNotifier = ref.read(authProvider.notifier);
    if (enabled) {
      final localAuth = ref.read(localAuthServiceProvider);
      final canAuth = await localAuth.canAuthenticate;
      if (canAuth) {
        final success = await localAuth.authenticate(
          localizedReason: 'Authenticate to enable biometric unlock',
        );
        if (success) {
          await authNotifier.setBiometricsEnabled(true);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Biometrics are not set up or supported on this device.',
              ),
            ),
          );
        }
      }
    } else {
      await authNotifier.setBiometricsEnabled(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final isAutoLockEnabled = ref.watch(autoLockProvider);
    final currentFont = ref.watch(fontFamilyProvider);
    final separatorFormat = ref.watch(numberSeparatorFormatProvider);
    final decimalDigits = ref.watch(decimalDigitsProvider);
    final isCurrencySpacingEnabled = ref.watch(currencySpacingProvider);
    final isLeftHanded = ref.watch(leftHandedModeProvider);
    final userProfile = ref.watch(userProfileProvider);
    final hasCustomPhoto =
        userProfile.imagePath != null &&
        userProfile.imagePath!.isNotEmpty &&
        File(userProfile.imagePath!).existsSync();

    final bgColor = isDark ? _kDarkBg : _kLightBg;
    final cardColor = isDark ? _kDarkCard : _kLightCard;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFDCE3EC);
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;

    final currencySymbol = worldCurrencies[baseCurrency] ?? '';
    final formattedSample = NumberFormatService.formatAmount(
      amount: 75000.0,
      separatorFormat: separatorFormat,
      decimalDigits: decimalDigits,
      withSpace: isCurrencySpacingEnabled,
      currencySymbol: currencySymbol,
    );

    final bottomClearance = MediaQuery.viewPaddingOf(context).bottom + 108;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/dashboard');
          }
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: bgColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: const AppBackButton(),
          title: Text(
            'Settings',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: textPrimary,
            ),
          ),
        ),
        body: ResponsiveCenter(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 8, 20, bottomClearance),
            children: [
              // Profile Card
              _buildProfileCard(
                userProfile: userProfile,
                hasCustomPhoto: hasCustomPhoto,
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                textPrimary: textPrimary,
                textMuted: textMuted,
                emerald: emerald,
              ),
              const SizedBox(height: 22),

              // Appearance & Controls
              _buildSectionHeader('APPEARANCE & CONTROLS', textMuted),
              const SizedBox(height: 8),
              _buildGroupCard(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  _buildSwitchRow(
                    icon: isDark
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    title: 'Dark Mode',
                    subtitle: isDark ? 'Obsidian dark canvas' : 'Alabaster light canvas',
                    value: isDark,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                    onChanged: (_) {
                      HapticFeedback.selectionClick();
                      ref.read(themeProvider.notifier).toggleTheme();
                    },
                  ),
                  _buildDivider(borderColor),
                  _buildActionRow(
                    icon: Icons.text_fields_rounded,
                    title: 'Typography',
                    subtitle: 'Interface font family',
                    trailingBadge: currentFont,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () => _showFontPickerSheet(context),
                  ),
                  _buildDivider(borderColor),
                  _buildHandednessRow(
                    isLeftHanded: isLeftHanded,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onChanged: (left) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(leftHandedModeProvider.notifier)
                          .setLeftHanded(left);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Currency & Formatting
              _buildSectionHeader('CURRENCY & FORMATTING', textMuted),
              const SizedBox(height: 8),
              _buildGroupCard(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  _buildActionRow(
                    icon: Icons.payments_outlined,
                    title: 'Base Currency',
                    subtitle: currencySymbol.isNotEmpty
                        ? '$baseCurrency ($currencySymbol)'
                        : baseCurrency,
                    trailingBadge: baseCurrency,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () => _showCurrencyPickerSheet(context),
                  ),
                  _buildDivider(borderColor),
                  _buildActionRow(
                    icon: Icons.format_list_numbered_rounded,
                    title: 'Number Format',
                    subtitle: separatorFormat.title,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () => _showNumberFormatSheet(context),
                  ),
                  _buildDivider(borderColor),
                  _buildActionRow(
                    icon: Icons.pin_outlined,
                    title: 'Decimal Places',
                    subtitle: formattedSample,
                    trailingBadge: '$decimalDigits',
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () => _showDecimalDigitsSheet(context),
                  ),
                  _buildDivider(borderColor),
                  _buildSwitchRow(
                    icon: Icons.space_bar_rounded,
                    title: 'Currency Spacing',
                    subtitle: isCurrencySpacingEnabled
                        ? 'Space after symbol (${currencySymbol.isEmpty ? '\$' : currencySymbol} 75,000)'
                        : 'Compact (${currencySymbol.isEmpty ? '\$' : currencySymbol}75,000)',
                    value: isCurrencySpacingEnabled,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                    onChanged: (val) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(currencySpacingProvider.notifier)
                          .toggleSpacing(val);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Security & Privacy
              _buildSectionHeader('SECURITY & PRIVACY', textMuted),
              const SizedBox(height: 8),
              _buildGroupCard(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  _buildActionRow(
                    icon: Icons.password_rounded,
                    title: authState.isPinSetup
                        ? 'Change Passcode'
                        : 'Set Up Passcode',
                    subtitle: authState.isPinSetup
                        ? 'Update your 4 digit local passcode'
                        : 'Add a 4 digit passcode to lock your vault',
                    trailingBadge: authState.isPinSetup ? 'Set' : 'Off',
                    trailingBadgeAccent: authState.isPinSetup ? emerald : null,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () {
                      if (authState.isPinSetup) {
                        _showChangePinSheet(context);
                      } else {
                        context.go('/pin-setup?from=settings');
                      }
                    },
                  ),
                  _buildDivider(borderColor),
                  _buildSwitchRow(
                    icon: Icons.fingerprint_rounded,
                    title: 'Biometric Unlock',
                    subtitle: 'Fingerprint or face authentication',
                    value: authState.isPinSetup && authState.isBiometricsEnabled,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                    onChanged: (val) {
                      if (!authState.isPinSetup) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Set up a passcode first to enable biometrics.',
                            ),
                          ),
                        );
                        return;
                      }
                      HapticFeedback.selectionClick();
                      _toggleBiometrics(val);
                    },
                  ),
                  _buildDivider(borderColor),
                  _buildSwitchRow(
                    icon: Icons.timer_outlined,
                    title: 'Auto Lock',
                    subtitle: 'Lock immediately when app is minimized',
                    value: authState.isPinSetup && isAutoLockEnabled,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    emerald: emerald,
                    onChanged: (val) {
                      if (!authState.isPinSetup) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Set up a passcode first to enable auto lock.',
                            ),
                          ),
                        );
                        return;
                      }
                      HapticFeedback.selectionClick();
                      ref.read(autoLockProvider.notifier).toggleAutoLock();
                    },
                  ),
                  _buildDivider(borderColor),
                  _buildActionRow(
                    icon: Icons.verified_user_outlined,
                    title: 'Vault Encryption',
                    subtitle: 'Hardware encrypted at rest',
                    trailingBadge: 'Active',
                    trailingBadgeAccent: emerald,
                    showChevron: false,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: null,
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Backup & Storage
              _buildSectionHeader('BACKUP & STORAGE', textMuted),
              const SizedBox(height: 8),
              _buildGroupCard(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  _buildActionRow(
                    icon: Icons.upload_file_outlined,
                    title: 'Export Backup (.zip)',
                    subtitle: 'Save a passphrase-encrypted vault archive',
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () async {
                      HapticFeedback.lightImpact();
                      final passphrase = await _promptBackupPassphrase(
                        context,
                        isExport: true,
                      );
                      if (passphrase == null || !context.mounted) return;
                      final success = await BackupService.exportBackup(
                        context,
                        passphrase: passphrase,
                      );
                      if (success && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Encrypted backup exported.'),
                          ),
                        );
                      }
                    },
                  ),
                  _buildDivider(borderColor),
                  _buildActionRow(
                    icon: Icons.file_download_outlined,
                    title: 'Restore Backup',
                    subtitle: 'Import vault from an exported zip archive',
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () async {
                      HapticFeedback.lightImpact();
                      final success = await BackupService.importBackup(
                        context,
                        ref,
                        requestPassphrase: () => _promptBackupPassphrase(
                          context,
                          isExport: false,
                        ),
                      );
                      if (success && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Database restored successfully.'),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // System
              _buildSectionHeader('SYSTEM', textMuted),
              const SizedBox(height: 8),
              _buildGroupCard(
                isDark: isDark,
                cardColor: cardColor,
                borderColor: borderColor,
                children: [
                  _buildActionRow(
                    icon: Icons.policy_outlined,
                    title: 'Privacy Policy',
                    subtitle: 'How your offline data is stored and protected',
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () => _showPrivacyPolicySheet(context),
                  ),
                  if (authState.isPinSetup) ...[
                    _buildDivider(borderColor),
                    _buildActionRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Lock Vault Now',
                      subtitle: 'Require passcode to reopen',
                      isDark: isDark,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        ref.read(authProvider.notifier).logout();
                      },
                    ),
                  ],
                  _buildDivider(borderColor),
                  _buildActionRow(
                    icon: Icons.delete_outline_rounded,
                    title: 'Reset App Data',
                    subtitle: 'Erase local database and start fresh',
                    isDanger: true,
                    isDark: isDark,
                    borderColor: borderColor,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    onTap: () => _showResetDataSheet(
                      context,
                      requirePin: authState.isPinSetup,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Center(
                child: Text(
                  'fineX  •  Local Encrypted Vault',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: textMuted.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard({
    required UserProfile userProfile,
    required bool hasCustomPhoto,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
  }) {
    final avatarBg =
        isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF1F5F9);

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            _showEditProfileSheet(context, userProfile);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: borderColor, width: 1.5),
                  ),
                  child: CircleAvatar(
                    backgroundColor: avatarBg,
                    backgroundImage: hasCustomPhoto
                        ? FileImage(File(userProfile.imagePath!))
                        : null,
                    child: hasCustomPhoto
                        ? null
                        : Text(
                            userProfile.initials,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userProfile.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        userProfile.email.isNotEmpty
                            ? userProfile.email
                            : 'Tap to edit profile details',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: avatarBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color textMuted) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: textMuted,
        ),
      ),
    );
  }

  Widget _buildGroupCard({
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }

  Widget _buildDivider(Color borderColor) {
    return Divider(height: 1, indent: 64, color: borderColor);
  }

  Widget _buildMonoIcon({
    required IconData icon,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    bool isDanger = false,
  }) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: isDanger
            ? AppTheme.dangerRed.withValues(alpha: 0.12)
            : (isDark
                ? Colors.white.withValues(alpha: 0.05)
                : const Color(0xFFF1F5F9)),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isDanger
              ? AppTheme.dangerRed.withValues(alpha: 0.25)
              : borderColor,
        ),
      ),
      child: Icon(
        icon,
        size: 18,
        color: isDanger ? AppTheme.dangerRed : textPrimary,
      ),
    );
  }

  Widget _buildActionRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    String? trailingBadge,
    Color? trailingBadgeAccent,
    bool showChevron = true,
    bool isDanger = false,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            _buildMonoIcon(
              icon: icon,
              isDark: isDark,
              borderColor: borderColor,
              textPrimary: textPrimary,
              isDanger: isDanger,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDanger ? AppTheme.dangerRed : textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailingBadge != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: trailingBadgeAccent != null
                      ? trailingBadgeAccent.withValues(alpha: 0.12)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: trailingBadgeAccent != null
                        ? trailingBadgeAccent.withValues(alpha: 0.35)
                        : borderColor,
                  ),
                ),
                child: Text(
                  trailingBadge,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: trailingBadgeAccent ?? textPrimary,
                  ),
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: textMuted.withValues(alpha: 0.7),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            _buildMonoIcon(
              icon: icon,
              isDark: isDark,
              borderColor: borderColor,
              textPrimary: textPrimary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: value,
              activeThumbColor: Colors.white,
              activeTrackColor: emerald,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHandednessRow({
    required bool isLeftHanded,
    required bool isDark,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required ValueChanged<bool> onChanged,
  }) {
    final pillBg =
        isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9);
    final activeBg =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeFg = isDark ? const Color(0xFF0B0D10) : Colors.white;

    Widget buildOption(String label, bool leftValue) {
      final selected = isLeftHanded == leftValue;
      return GestureDetector(
        onTap: () => onChanged(leftValue),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? activeFg : textMuted,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          _buildMonoIcon(
            icon: Icons.pan_tool_alt_outlined,
            isDark: isDark,
            borderColor: borderColor,
            textPrimary: textPrimary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dock Alignment',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isLeftHanded ? 'Left handed (+ on left)' : 'Right handed (+ on right)',
                  style: TextStyle(fontSize: 12, color: textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                buildOption('Left', true),
                buildOption('Right', false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetHeader({
    required BuildContext ctx,
    required String title,
    String? subtitle,
    required Color textPrimary,
    required Color textMuted,
    required Color secondarySurface,
    required Color borderColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12.5, color: textMuted),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: () => Navigator.pop(ctx),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: secondarySurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Icon(Icons.close_rounded, size: 17, color: textMuted),
          ),
        ),
      ],
    );
  }

  InputDecoration _sheetInputDecoration({
    required String label,
    String? hint,
    IconData? prefixIcon,
    required Color secondarySurface,
    required Color borderColor,
    required Color focusColor,
    bool hasError = false,
  }) {
    final activeBorderColor = hasError ? AppTheme.dangerRed : borderColor;
    final activeFocusColor = hasError ? AppTheme.dangerRed : focusColor;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 19) : null,
      filled: true,
      fillColor: secondarySurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: activeBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: activeBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: activeFocusColor, width: 1.4),
      ),
    );
  }

  void _showEditProfileSheet(BuildContext context, UserProfile profile) {
    final nameController = TextEditingController(text: profile.name);
    final emailController = TextEditingController(text: profile.email);
    String? selectedImagePath = profile.imagePath;
    bool isImageRemoved = false;

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
            final textPrimary =
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
            final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
            final borderColor = AppModalSheet.borderColor(isDark);

            final currentImagePath = isImageRemoved ? null : selectedImagePath;
            final hasCustomImage =
                currentImagePath != null &&
                currentImagePath.isNotEmpty &&
                File(currentImagePath).existsSync();

            return AppModalSheet(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSheetHeader(
                      ctx: ctx,
                      title: 'Edit Profile',
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                    ),
                    const SizedBox(height: 18),

                    Center(
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: borderColor,
                                    width: 1.5,
                                  ),
                                ),
                                child: CircleAvatar(
                                  backgroundColor: secondarySurface,
                                  backgroundImage: hasCustomImage
                                      ? FileImage(File(currentImagePath))
                                      : null,
                                  child: hasCustomImage
                                      ? null
                                      : Text(
                                          profile.initials,
                                          style: TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary,
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: () async {
                                    final result = await FilePicker.platform
                                        .pickFiles(type: FileType.image);
                                    if (result != null &&
                                        result.files.single.path != null) {
                                      setModalState(() {
                                        selectedImagePath =
                                            result.files.single.path;
                                        isImageRemoved = false;
                                      });
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: emerald,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  final result = await FilePicker.platform
                                      .pickFiles(type: FileType.image);
                                  if (result != null &&
                                      result.files.single.path != null) {
                                    setModalState(() {
                                      selectedImagePath =
                                          result.files.single.path;
                                      isImageRemoved = false;
                                    });
                                  }
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: emerald,
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                                child: const Text(
                                  'Change Photo',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (hasCustomImage) ...[
                                const SizedBox(width: 4),
                                TextButton(
                                  onPressed: () {
                                    setModalState(() {
                                      isImageRemoved = true;
                                      selectedImagePath = null;
                                    });
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.dangerRed,
                                    minimumSize: Size.zero,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                  ),
                                  child: const Text(
                                    'Remove',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: nameController,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: _sheetInputDecoration(
                        label: 'Display Name',
                        hint: 'e.g. Alex Morgan',
                        prefixIcon: Icons.person_outline_rounded,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        focusColor: emerald,
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: _sheetInputDecoration(
                        label: 'Email Address',
                        hint: 'e.g. alex@example.com',
                        prefixIcon: Icons.email_outlined,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        focusColor: emerald,
                      ),
                    ),
                    const SizedBox(height: 22),

                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          final name = nameController.text.trim();
                          final email = emailController.text.trim();
                          if (name.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a display name.'),
                              ),
                            );
                            return;
                          }

                          HapticFeedback.lightImpact();
                          await ref
                              .read(userProfileProvider.notifier)
                              .updateProfile(
                                name: name,
                                email: email,
                                imagePath:
                                    isImageRemoved ? null : selectedImagePath,
                                clearImage: isImageRemoved,
                              );

                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Profile updated.'),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: emerald,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showFontPickerSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final currentFont = ref.read(fontFamilyProvider);
    final fonts = [
      {
        'id': 'Plus Jakarta Sans',
        'title': 'Plus Jakarta Sans',
        'subtitle': 'Clean geometric sans serif',
        'style': GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      },
      {
        'id': 'Inter',
        'title': 'Inter',
        'subtitle': 'Crisp neutral interface typeface',
        'style': GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      },
      {
        'id': 'Outfit',
        'title': 'Outfit',
        'subtitle': 'Modern rounded geometric style',
        'style': GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700),
      },
      {
        'id': 'Poppins',
        'title': 'Poppins',
        'subtitle': 'Friendly wide letterforms',
        'style': GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
      },
    ];

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
        final textPrimary =
            isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
        final textMuted =
            isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
        final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
        final borderColor = AppModalSheet.borderColor(isDark);

        return AppModalSheet(
          includeKeyboardInset: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSheetHeader(
                  ctx: ctx,
                  title: 'Typography',
                  subtitle: 'Choose your preferred app typeface',
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  secondarySurface: secondarySurface,
                  borderColor: borderColor,
                ),
                const SizedBox(height: 16),
                ...fonts.map((f) {
                  final fontId = f['id'] as String;
                  final isSelected = fontId == currentFont;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(fontFamilyProvider.notifier)
                            .setFontFamily(fontId);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? emerald.withValues(alpha: 0.12)
                              : secondarySurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? emerald : borderColor,
                            width: isSelected ? 1.4 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    f['title'] as String,
                                    style: (f['style'] as TextStyle).copyWith(
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    f['subtitle'] as String,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              size: 20,
                              color: isSelected ? emerald : textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showCurrencyPickerSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final currentCurrency = ref.read(baseCurrencyProvider);
    final currencyList = worldCurrencies.keys.toList()..sort();
    String searchQuery = '';

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
            final textPrimary =
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
            final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
            final borderColor = AppModalSheet.borderColor(isDark);

            final filteredCurrencies = currencyList
                .where(
                  (c) => c.toLowerCase().contains(searchQuery.toLowerCase()),
                )
                .toList();

            return AppModalSheet(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.62,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSheetHeader(
                      ctx: ctx,
                      title: 'Base Currency',
                      subtitle: 'Used across accounts, totals, and analytics',
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: _sheetInputDecoration(
                        label: 'Search currency',
                        hint: 'USD, LKR, EUR, GBP...',
                        prefixIcon: Icons.search_rounded,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        focusColor: emerald,
                      ),
                      onChanged: (val) =>
                          setModalState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: filteredCurrencies.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final curr = filteredCurrencies[index];
                          final symbol = worldCurrencies[curr] ?? '';
                          final isSelected = curr == currentCurrency;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(baseCurrencyProvider.notifier)
                                  .setCurrency(curr);
                              Navigator.pop(ctx);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? emerald.withValues(alpha: 0.12)
                                    : secondarySurface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected ? emerald : borderColor,
                                  width: isSelected ? 1.4 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      symbol.isNotEmpty
                                          ? '$curr  ($symbol)'
                                          : curr,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.circle_outlined,
                                    size: 19,
                                    color: isSelected ? emerald : textMuted,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showNumberFormatSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final currentFormat = ref.read(numberSeparatorFormatProvider);
    final baseCurrency = ref.read(baseCurrencyProvider);
    final symbol = worldCurrencies[baseCurrency] ?? '\$';
    final decimalDigits = ref.read(decimalDigitsProvider);
    final withSpace = ref.read(currencySpacingProvider);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
        final textPrimary =
            isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
        final textMuted =
            isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
        final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
        final borderColor = AppModalSheet.borderColor(isDark);

        return AppModalSheet(
          includeKeyboardInset: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSheetHeader(
                  ctx: ctx,
                  title: 'Number Format',
                  subtitle: 'Choose thousands and decimal separators',
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  secondarySurface: secondarySurface,
                  borderColor: borderColor,
                ),
                const SizedBox(height: 16),
                ...NumberSeparatorFormat.values.map((format) {
                  final isSelected = format == currentFormat;
                  final preview = NumberFormatService.formatAmount(
                    amount: 1234567.89,
                    separatorFormat: format,
                    decimalDigits: decimalDigits,
                    withSpace: withSpace,
                    currencySymbol: symbol,
                  );

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(numberSeparatorFormatProvider.notifier)
                            .setFormat(format);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? emerald.withValues(alpha: 0.12)
                              : secondarySurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? emerald : borderColor,
                            width: isSelected ? 1.4 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    format.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    preview,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: isSelected ? emerald : textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              size: 20,
                              color: isSelected ? emerald : textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDecimalDigitsSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final currentDigits = ref.read(decimalDigitsProvider);
    final currentFormat = ref.read(numberSeparatorFormatProvider);
    final baseCurrency = ref.read(baseCurrencyProvider);
    final symbol = worldCurrencies[baseCurrency] ?? '\$';
    final withSpace = ref.read(currencySpacingProvider);

    final options = [
      {'digits': 0, 'label': '0 Decimals (Whole numbers)'},
      {'digits': 2, 'label': '2 Decimals (Standard .00)'},
      {'digits': 3, 'label': '3 Decimals (High precision .000)'},
    ];

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
        final textPrimary =
            isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
        final textMuted =
            isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
        final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
        final borderColor = AppModalSheet.borderColor(isDark);

        return AppModalSheet(
          includeKeyboardInset: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSheetHeader(
                ctx: ctx,
                title: 'Decimal Places',
                subtitle: 'Control numeric precision across balances',
                textPrimary: textPrimary,
                textMuted: textMuted,
                secondarySurface: secondarySurface,
                borderColor: borderColor,
              ),
              const SizedBox(height: 16),
              ...options.map((opt) {
                final digits = opt['digits'] as int;
                final label = opt['label'] as String;
                final isSelected = digits == currentDigits;
                final preview = NumberFormatService.formatAmount(
                  amount: 75432.50,
                  separatorFormat: currentFormat,
                  decimalDigits: digits,
                  withSpace: withSpace,
                  currencySymbol: symbol,
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(decimalDigitsProvider.notifier)
                          .setDigits(digits);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? emerald.withValues(alpha: 0.12)
                            : secondarySurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? emerald : borderColor,
                          width: isSelected ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  preview,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: isSelected ? emerald : textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 20,
                            color: isSelected ? emerald : textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showChangePinSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    int currentStep = 1; // 1: Current, 2: New, 3: Confirm
    String oldPin = '';
    String newPin = '';
    final pinController = TextEditingController();
    String? errorMessage;
    bool isProcessing = false;

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
            final textPrimary =
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
            final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
            final borderColor = AppModalSheet.borderColor(isDark);

            final String stepTitle;
            final String stepSubtitle;
            final String buttonText;
            if (currentStep == 1) {
              stepTitle = 'Current Passcode';
              stepSubtitle = 'Step 1 of 3  •  Verify your existing 4 digit code';
              buttonText = 'Verify';
            } else if (currentStep == 2) {
              stepTitle = 'New Passcode';
              stepSubtitle = 'Step 2 of 3  •  Choose a new 4 digit code';
              buttonText = 'Continue';
            } else {
              stepTitle = 'Confirm Passcode';
              stepSubtitle = 'Step 3 of 3  •  Re-enter your new passcode';
              buttonText = 'Update Passcode';
            }

            return AppModalSheet(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSheetHeader(
                    ctx: ctx,
                    title: stepTitle,
                    subtitle: stepSubtitle,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      letterSpacing: 12,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                    decoration: _sheetInputDecoration(
                      label: '4 Digit Passcode',
                      hint: '••••',
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      focusColor: emerald,
                      hasError: errorMessage != null,
                    ).copyWith(counterText: ''),
                    onChanged: (_) {
                      if (errorMessage != null) {
                        setModalState(() => errorMessage = null);
                      }
                    },
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 16,
                          color: AppTheme.dangerRed,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            errorMessage!,
                            style: const TextStyle(
                              color: AppTheme.dangerRed,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isProcessing
                          ? null
                          : () async {
                              final entered = pinController.text.trim();
                              if (entered.length != 4) {
                                setModalState(() {
                                  errorMessage =
                                      'Please enter a valid 4 digit code.';
                                });
                                return;
                              }

                              if (currentStep == 1) {
                                setModalState(() {
                                  isProcessing = true;
                                  errorMessage = null;
                                });
                                final isValid = await ref
                                    .read(authProvider.notifier)
                                    .checkCurrentPin(entered);
                                if (!isValid) {
                                  setModalState(() {
                                    isProcessing = false;
                                    errorMessage =
                                        'Incorrect current passcode.';
                                  });
                                  return;
                                }
                                oldPin = entered;
                                pinController.clear();
                                setModalState(() {
                                  isProcessing = false;
                                  currentStep = 2;
                                });
                              } else if (currentStep == 2) {
                                if (entered == oldPin) {
                                  setModalState(() {
                                    errorMessage =
                                        'New passcode must differ from the old one.';
                                  });
                                  return;
                                }
                                newPin = entered;
                                pinController.clear();
                                setModalState(() => currentStep = 3);
                              } else {
                                if (entered != newPin) {
                                  setModalState(() {
                                    errorMessage = 'Passcodes do not match.';
                                  });
                                  return;
                                }
                                setModalState(() => isProcessing = true);
                                await ref
                                    .read(authProvider.notifier)
                                    .savePin(newPin);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Passcode updated successfully.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: emerald,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: isProcessing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              buttonText,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showResetDataSheet(BuildContext context, {required bool requirePin}) {
    HapticFeedback.mediumImpact();
    final pinController = TextEditingController();
    String? errorMessage;
    bool isProcessing = false;

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final textPrimary =
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
            final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
            final borderColor = AppModalSheet.borderColor(isDark);

            return AppModalSheet(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSheetHeader(
                    ctx: ctx,
                    title: 'Reset All Data',
                    subtitle: 'This action cannot be undone',
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                    secondarySurface: secondarySurface,
                    borderColor: borderColor,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.dangerRed.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      'All accounts, transactions, categories, schedules, and settings will be permanently erased from this device.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  if (requirePin) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: pinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 4,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        letterSpacing: 10,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                      decoration: _sheetInputDecoration(
                        label: 'Enter Passcode to Confirm',
                        hint: '••••',
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        focusColor: AppTheme.dangerRed,
                        hasError: errorMessage != null,
                      ).copyWith(counterText: ''),
                      onChanged: (_) {
                        if (errorMessage != null) {
                          setModalState(() => errorMessage = null);
                        }
                      },
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: AppTheme.dangerRed,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: AppActionButton(
                          icon: Icons.close_rounded,
                          label: 'Cancel',
                          onTap: () => Navigator.pop(ctx),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            onPressed: isProcessing
                                ? null
                                : () async {
                                    if (requirePin) {
                                      final enteredPin =
                                          pinController.text.trim();
                                      if (enteredPin.length != 4) {
                                        setModalState(() {
                                          errorMessage =
                                              'Please enter your 4 digit passcode.';
                                        });
                                        return;
                                      }
                                      setModalState(() {
                                        isProcessing = true;
                                        errorMessage = null;
                                      });
                                      final isValid = await ref
                                          .read(authProvider.notifier)
                                          .checkCurrentPin(enteredPin);
                                      if (!isValid) {
                                        setModalState(() {
                                          isProcessing = false;
                                          errorMessage = 'Incorrect passcode.';
                                        });
                                        return;
                                      }
                                    } else {
                                      setModalState(() => isProcessing = true);
                                    }

                                    if (ctx.mounted) Navigator.pop(ctx);
                                    await ref
                                        .read(authProvider.notifier)
                                        .resetAll();
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.dangerRed,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: isProcessing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Reset Data',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showPrivacyPolicySheet(BuildContext context) {
    HapticFeedback.lightImpact();
    showAppModalSheet<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
        final textPrimary =
            isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
        final textMuted =
            isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
        final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
        final borderColor = AppModalSheet.borderColor(isDark);

        Widget buildPoint(String title, String body) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: textMuted,
                  ),
                ),
              ],
            ),
          );
        }

        return AppModalSheet(
          includeKeyboardInset: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSheetHeader(
                  ctx: ctx,
                  title: 'Privacy Policy',
                  subtitle: 'Your financial data stays on your device',
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                  secondarySurface: secondarySurface,
                  borderColor: borderColor,
                ),
                const SizedBox(height: 16),
                buildPoint(
                  'Local Storage Only',
                  'All accounts, transactions, categories, and schedules are stored exclusively on your device inside an encrypted SQLCipher database.',
                ),
                buildPoint(
                  'No Tracking or Cloud Sync',
                  'fineX does not collect, transmit, or share your financial records, profile details, or usage analytics with any external server.',
                ),
                buildPoint(
                  'Hardware Key Security',
                  'Your passcode and database encryption key are stored in your device secure storage. Biometric authentication is handled directly by your operating system.',
                ),
                buildPoint(
                  'User Controlled Exports',
                  'Backup archives (.zip) are created only when you initiate an export and are shared only where you choose.',
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: emerald,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Got It',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<String?> _promptBackupPassphrase(
    BuildContext context, {
    required bool isExport,
  }) async {
    final passController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscure = true;
    String? errorText;

    return showAppModalSheet<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
            final textPrimary =
                isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
            final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
            final borderColor = AppModalSheet.borderColor(isDark);

            return AppModalSheet(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSheetHeader(
                      ctx: ctx,
                      title: isExport
                          ? 'Encrypt Backup Archive'
                          : 'Decrypt Backup Archive',
                      subtitle: isExport
                          ? 'Choose a passphrase to lock your backup file'
                          : 'Enter the passphrase used when exporting this archive',
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: passController,
                      obscureText: obscure,
                      autofocus: true,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: _sheetInputDecoration(
                        label: 'Backup Passphrase',
                        hint: isExport ? 'Minimum 6 characters' : 'Enter passphrase',
                        prefixIcon: Icons.key_outlined,
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        focusColor: emerald,
                        hasError: errorText != null,
                      ).copyWith(
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                            color: textMuted,
                          ),
                          onPressed: () =>
                              setModalState(() => obscure = !obscure),
                        ),
                      ),
                      onChanged: (_) {
                        if (errorText != null) {
                          setModalState(() => errorText = null);
                        }
                      },
                    ),
                    if (isExport) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: confirmController,
                        obscureText: obscure,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                        decoration: _sheetInputDecoration(
                          label: 'Confirm Passphrase',
                          hint: 'Re-enter passphrase',
                          prefixIcon: Icons.lock_outline_rounded,
                          secondarySurface: secondarySurface,
                          borderColor: borderColor,
                          focusColor: emerald,
                          hasError: errorText != null,
                        ),
                        onChanged: (_) {
                          if (errorText != null) {
                            setModalState(() => errorText = null);
                          }
                        },
                      ),
                    ],
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.dangerRed,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          final pass = passController.text;
                          if (isExport && pass.length < 6) {
                            setModalState(() {
                              errorText =
                                  'Use at least 6 characters for backup security.';
                            });
                            return;
                          }
                          if (isExport && pass != confirmController.text) {
                            setModalState(() {
                              errorText = 'Passphrases do not match.';
                            });
                            return;
                          }
                          if (!isExport && pass.isEmpty) {
                            setModalState(() {
                              errorText = 'Please enter your backup passphrase.';
                            });
                            return;
                          }
                          HapticFeedback.lightImpact();
                          Navigator.pop(ctx, pass);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: emerald,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          isExport ? 'Encrypt & Export' : 'Decrypt & Restore',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
