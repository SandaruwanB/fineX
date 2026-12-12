import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../accounts_provider.dart';
import '../../transactions/presentation/fast_log_modal.dart';

const _kDarkBg = Color(0xFF0B0D10);
const _kDarkCard = Color(0xFF14171D);
const _kLightBg = Color(0xFFF4F6F9);
const _kLightCard = Color(0xFFFFFFFF);
const _kEmeraldDark = Color(0xFF10B981);
const _kEmeraldLight = Color(0xFF059669);

class AccountsPage extends ConsumerStatefulWidget {
  const AccountsPage({super.key});

  @override
  ConsumerState<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends ConsumerState<AccountsPage> {
  static const _accountTypes = <(String, String, IconData)>[
    ('checking', 'Checking', Icons.account_balance_rounded),
    ('savings', 'Savings', Icons.savings_rounded),
    ('cash', 'Cash', Icons.payments_rounded),
    ('credit', 'Credit Card', Icons.credit_card_rounded),
    ('loan', 'Loan', Icons.receipt_long_rounded),
  ];

  static const _swatchColors = <Color>[
    Color(0xFF10B981), // Emerald
    Color(0xFF38BDF8), // Sky
    Color(0xFFF59E0B), // Amber
    Color(0xFF8B5CF6), // Violet
    Color(0xFFEF4444), // Crimson
    Color(0xFF64748B), // Slate
  ];

  Future<void> _onRefresh() async {
    await ref.read(accountsProvider.notifier).loadAccounts();
  }

  void _showTransferModal() {
    HapticFeedback.lightImpact();
    showAppModalSheet<void>(
      context: context,
      builder: (_) => const FastLogModal(initialFlow: 'TRANSFER'),
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'savings':
        return Icons.savings_rounded;
      case 'credit':
        return Icons.credit_card_rounded;
      case 'cash':
        return Icons.payments_rounded;
      case 'loan':
        return Icons.receipt_long_rounded;
      case 'checking':
      default:
        return Icons.account_balance_rounded;
    }
  }

  String _labelForType(String type) {
    switch (type) {
      case 'savings':
        return 'Savings';
      case 'credit':
        return 'Credit Card';
      case 'cash':
        return 'Cash Wallet';
      case 'loan':
        return 'Loan';
      case 'checking':
      default:
        return 'Checking';
    }
  }

  void _showAccountFormSheet({Account? existing}) {
    HapticFeedback.lightImpact();
    final isEditing = existing != null;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final balanceController = TextEditingController(
      text: existing == null
          ? ''
          : (existing.balance == 0.0
              ? '0'
              : (existing.balance == existing.balance.roundToDouble()
                  ? existing.balance.toInt().toString()
                  : existing.balance.toString())),
    );

    String selectedType = existing?.type ?? 'checking';
    Color selectedColor = existing?.color ?? _swatchColors.first;
    bool isDefault = existing?.isDefault ?? ref.read(accountsProvider).isEmpty;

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
            final isLiability =
                selectedType == 'credit' || selectedType == 'loan';

            return AppModalSheet(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Account' : 'Add Account',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: textPrimary,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isEditing && !existing.isSystem) ...[
                              InkWell(
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _confirmDeleteAccount(this.context, existing);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppTheme.dangerRed
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 17,
                                    color: AppTheme.dangerRed,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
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
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Account Name
                    TextField(
                      controller: nameController,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Account or Card Name',
                        hintText: 'e.g. Main Bank, Cash Wallet',
                        filled: true,
                        fillColor: secondarySurface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: emerald, width: 1.4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Balance Field (Editable on Create or System Account; Locked on User Edit)
                    if (!isEditing || existing.isSystem) ...[
                      TextField(
                        controller: balanceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: isLiability
                              ? 'Current Balance / Owed'
                              : 'Starting Balance',
                          hintText: '0.00',
                          filled: true,
                          fillColor: secondarySurface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: emerald, width: 1.4),
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: secondarySurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 17,
                              color: textMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Current Balance',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: textMuted,
                                    ),
                                  ),
                                  Text(
                                    'Updated automatically from transactions',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: textMuted.withValues(alpha: 0.8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            CurrencyDisplay(
                              amount: isLiability
                                  ? -existing.balance.abs()
                                  : existing.balance,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: isLiability
                                    ? AppTheme.dangerRed
                                    : textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Account Type Tactile Pills
                    Text(
                      'ACCOUNT TYPE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _accountTypes.map((t) {
                        final isSelected = selectedType == t.$1;
                        final activeBg = isDark
                            ? const Color(0xFFF8FAFC)
                            : const Color(0xFF0F172A);
                        final activeFg =
                            isDark ? const Color(0xFF0B0D10) : Colors.white;
                        return InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setModalState(() => selectedType = t.$1);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected ? activeBg : secondarySurface,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: isSelected ? activeBg : borderColor,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  t.$3,
                                  size: 14,
                                  color: isSelected ? activeFg : textMuted,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  t.$2,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected ? activeFg : textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // Accent Dot Color Picker
                    Text(
                      'COLOR TAG',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: _swatchColors.map((color) {
                        final isSelected =
                            selectedColor.toARGB32() == color.toARGB32();
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setModalState(() => selectedColor = color);
                          },
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? (isDark ? Colors.white : const Color(0xFF0F172A))
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: isSelected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // Default Account Toggle
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: secondarySurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Default Account',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  'Pre-selected for quick logging',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: isDefault,
                            activeTrackColor: emerald,
                            onChanged: (val) {
                              HapticFeedback.selectionClick();
                              setModalState(() => isDefault = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Bottom Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: textPrimary,
                              side: BorderSide(color: borderColor),
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              final name = nameController.text.trim();
                              if (name.isEmpty) {
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter an account name.'),
                                  ),
                                );
                                return;
                              }
                              HapticFeedback.mediumImpact();
                              if (isEditing) {
                                final double? updatedBalance = existing.isSystem
                                    ? double.tryParse(
                                          balanceController.text.trim(),
                                        ) ??
                                        existing.balance
                                    : null;
                                ref
                                    .read(accountsProvider.notifier)
                                    .updateAccount(
                                      id: existing.id,
                                      name: name,
                                      balance: updatedBalance,
                                      type: selectedType,
                                      color: selectedColor,
                                      isDefault: isDefault,
                                    );
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Account updated.'),
                                  ),
                                );
                              } else {
                                final balance = double.tryParse(
                                      balanceController.text.trim(),
                                    ) ??
                                    0.0;
                                ref.read(accountsProvider.notifier).addAccount(
                                      name,
                                      balance,
                                      selectedType,
                                      selectedColor,
                                      isDefault: isDefault,
                                    );
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text('"$name" added.'),
                                  ),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: emerald,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              isEditing ? 'Save Changes' : 'Add Account',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ),
                      ],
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

  void _confirmDeleteAccount(BuildContext context, Account account) {
    HapticFeedback.lightImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Unlink Account?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "${account.name}" from your accounts? Past transactions will remain in history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(accountsProvider.notifier).deleteAccount(account.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${account.name} unlinked.')),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(84, 42),
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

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

    final List<Account> liquidAccounts = [];
    final List<Account> liabilityAccounts = [];
    double liquidTotal = 0.0;
    double liabilityTotal = 0.0;

    for (final acc in accounts) {
      if (acc.type == 'credit' || acc.type == 'loan') {
        liabilityAccounts.add(acc);
        liabilityTotal += acc.balance.abs();
      } else {
        liquidAccounts.add(acc);
        liquidTotal += acc.balance;
      }
    }

    final totalBalance = liquidTotal - liabilityTotal;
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
            'Accounts & Cards',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: textPrimary,
            ),
          ),
          actions: [
            _buildHeaderIconButton(
              icon: Icons.swap_horiz_rounded,
              tooltip: 'Transfer Funds',
              cardColor: cardColor,
              borderColor: borderColor,
              iconColor: textPrimary,
              onTap: _showTransferModal,
            ),
            const SizedBox(width: 8),
            _buildHeaderIconButton(
              icon: Icons.add_rounded,
              tooltip: 'Add Account',
              cardColor: emerald.withValues(alpha: 0.14),
              borderColor: emerald.withValues(alpha: 0.55),
              iconColor: emerald,
              onTap: () => _showAccountFormSheet(),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: ResponsiveCenter(
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            color: emerald,
            backgroundColor: cardColor,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomClearance),
              children: [
                // Hero Net Worth Summary Card (Matches Dashboard)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: borderColor),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Net Worth',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CurrencyDisplay(
                        amount: totalBalance,
                        fitScale: true,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.0,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(height: 1, color: borderColor),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cash & Bank',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                CurrencyDisplay(
                                  amount: liquidTotal,
                                  fitScale: true,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 30, color: borderColor),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Credit & Debt',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                CurrencyDisplay(
                                  amount: liabilityTotal,
                                  fitScale: true,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: liabilityTotal > 0
                                        ? AppTheme.dangerRed
                                        : textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                if (accounts.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 42,
                    ),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 22,
                            color: textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No Accounts Yet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap + above to add your first bank account, wallet, or card.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (liquidAccounts.isNotEmpty) ...[
                    _buildSectionHeader(
                      title: 'CASH & BANK',
                      count: liquidAccounts.length,
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildAccountsGroupCard(
                      items: liquidAccounts,
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (liabilityAccounts.isNotEmpty) ...[
                    _buildSectionHeader(
                      title: 'CREDIT & DEBT',
                      count: liabilityAccounts.length,
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildAccountsGroupCard(
                      items: liabilityAccounts,
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required Color cardColor,
    required Color borderColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor),
          ),
          child: Icon(icon, size: 19, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required Color textMuted,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: textMuted,
            ),
          ),
          Text(
            '$count ${count == 1 ? 'account' : 'accounts'}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountsGroupCard({
    required List<Account> items,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required Color emerald,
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
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Column(
          children: List.generate(items.length, (index) {
            final account = items[index];
            final isLast = index == items.length - 1;
            final isLiability =
                account.type == 'credit' || account.type == 'loan';

            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showAccountFormSheet(existing: account),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          // Monochrome Icon Box with Subtle Color Indicator Dot
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : const Color(0xFFF4F6F9),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Icon(
                                  _iconForType(account.type),
                                  size: 19,
                                  color: textPrimary,
                                ),
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: account.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: cardColor,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 13),

                          // Name & Type
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        account.name,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (account.isDefault) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              emerald.withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          'Default',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: emerald,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _labelForType(account.type),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Balance Value
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              CurrencyDisplay(
                                amount: isLiability
                                    ? -account.balance.abs()
                                    : account.balance,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isLiability
                                      ? AppTheme.dangerRed
                                      : textPrimary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                isLiability ? 'Outstanding' : 'Available',
                                style: TextStyle(
                                  fontSize: 10.5,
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
                if (!isLast)
                  Padding(
                    padding: const EdgeInsets.only(left: 71, right: 16),
                    child: Container(height: 1, color: borderColor),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
