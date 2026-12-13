import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_icons.dart';
import '../../../core/services/preference_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../../../core/widgets/currency_display.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../accounts_provider.dart';
import '../../categories/categories_provider.dart';
import '../../transactions/presentation/fast_log_modal.dart';
import '../../transactions/transaction_model.dart';
import '../../transactions/transactions_provider.dart';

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
  String _selectedFilter = 'ALL'; // 'ALL', 'BANK', 'CASH', 'CREDIT'

  static const _accountTypes = <(String, String, IconData)>[
    ('checking', 'Checking', Icons.account_balance_rounded),
    ('savings', 'Savings', Icons.savings_rounded),
    ('cash', 'Cash', Icons.payments_rounded),
    ('credit', 'Credit Card', Icons.credit_card_rounded),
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
    await ref.read(transactionsProvider.notifier).loadTransactions();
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
      case 'checking':
      default:
        return 'Checking';
    }
  }

  Color _utilizationColor(double ratio, Color emerald) {
    if (ratio >= 0.70) return AppTheme.dangerRed;
    if (ratio >= 0.30) return AppTheme.goldAccent;
    return emerald;
  }

  String? _dueCountdownLabel(Account account) {
    final nextDue = account.nextDueDate;
    if (nextDue == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = nextDue.difference(today).inDays;
    if (diff == 0) return 'Due today';
    if (diff == 1) return 'Due tomorrow';
    if (diff <= 7) return 'Due in $diff days';
    return 'Due ${DateFormat('dd MMM').format(nextDue)}';
  }

  // ===========================================================================
  // PAY CREDIT CARD BILL SHEET (PURE TRANSFER: BANK/CASH -> CREDIT CARD)
  // ===========================================================================

  void _showPayCardBillSheet(Account creditCard) {
    HapticFeedback.lightImpact();
    final accounts = ref.read(accountsProvider);
    final sourceAccounts =
        accounts.where((a) => !a.isCreditCard && a.id != creditCard.id).toList();

    if (sourceAccounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a bank or cash account first to pay this card.'),
        ),
      );
      return;
    }

    String selectedSourceId = sourceAccounts
        .firstWhere((a) => a.isDefault, orElse: () => sourceAccounts.first)
        .id;
    final outstanding = creditCard.creditUsed;
    final amountController = TextEditingController(
      text: outstanding > 0
          ? (outstanding == outstanding.roundToDouble()
              ? outstanding.toInt().toString()
              : outstanding.toStringAsFixed(2))
          : '',
    );
    final noteController = TextEditingController(text: 'Credit Card Bill Payment');

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pay Card Bill',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              creditCard.name,
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                          ],
                        ),
                      ),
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
                  const SizedBox(height: 16),

                  // Pay From Selector Pills
                  Text(
                    'PAY FROM',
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
                    children: sourceAccounts.map((acc) {
                      final isSelected = acc.id == selectedSourceId;
                      final activeBg = isDark
                          ? const Color(0xFFF8FAFC)
                          : const Color(0xFF0F172A);
                      final activeFg =
                          isDark ? const Color(0xFF0B0D10) : Colors.white;
                      return InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setModalState(() => selectedSourceId = acc.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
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
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: acc.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                acc.name,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected ? activeFg : textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Payment Amount Input
                  TextField(
                    controller: amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Payment Amount',
                      hintText: '0.00',
                      filled: true,
                      fillColor: secondarySurface,
                      suffixIcon: outstanding > 0
                          ? TextButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                amountController.text = outstanding ==
                                        outstanding.roundToDouble()
                                    ? outstanding.toInt().toString()
                                    : outstanding.toStringAsFixed(2);
                              },
                              child: Text(
                                'Full',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: emerald,
                                ),
                              ),
                            )
                          : null,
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
                  const SizedBox(height: 12),

                  // Optional Note
                  TextField(
                    controller: noteController,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Reference Note',
                      filled: true,
                      fillColor: secondarySurface,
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
                  const SizedBox(height: 20),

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
                          onPressed: () async {
                            final amount = double.tryParse(
                                  amountController.text.trim(),
                                ) ??
                                0.0;
                            if (amount <= 0) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text('Enter a valid payment amount.'),
                                ),
                              );
                              return;
                            }
                            HapticFeedback.heavyImpact();
                            await ref
                                .read(transactionsProvider.notifier)
                                .addTransaction(
                                  flowDirection: 'TRANSFER',
                                  transactionType: 'TRANSFER',
                                  amount: amount,
                                  categoryId: null,
                                  accountId: selectedSourceId,
                                  transferTargetAccountId: creditCard.id,
                                  baseCurrencyAmount: amount,
                                  exchangeRate: 1.0,
                                  timestamp: DateTime.now(),
                                  description: noteController.text.trim().isEmpty
                                      ? 'Credit Card Bill Payment'
                                      : noteController.text.trim(),
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Card payment recorded for ${creditCard.name}.',
                                  ),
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
                          child: const Text(
                            'Confirm Payment',
                            style: TextStyle(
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
      ),
    );
  }

  // ===========================================================================
  // ADD CARD INTEREST / FEE SHEET (SEPARATE EXPENSE ON CREDIT CARD)
  // ===========================================================================

  void _showAddCardFeeSheet(Account creditCard) {
    HapticFeedback.lightImpact();
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    String selectedFeeType = 'Interest Charge';

    const feeTypes = [
      'Interest Charge',
      'Late Fee',
      'Annual Fee',
      'Bank Charge',
    ];

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add Interest or Fee',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              'Adds directly to ${creditCard.name} balance',
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                          ],
                        ),
                      ),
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
                  const SizedBox(height: 16),

                  // Fee Type Chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: feeTypes.map((fee) {
                      final isSelected = selectedFeeType == fee;
                      final activeBg = isDark
                          ? const Color(0xFFF8FAFC)
                          : const Color(0xFF0F172A);
                      final activeFg =
                          isDark ? const Color(0xFF0B0D10) : Colors.white;
                      return InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setModalState(() => selectedFeeType = fee);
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
                          child: Text(
                            fee,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? activeFg : textPrimary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Fee Amount
                  TextField(
                    controller: amountController,
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Charge Amount',
                      hintText: '0.00',
                      filled: true,
                      fillColor: secondarySurface,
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
                        borderSide: const BorderSide(
                          color: AppTheme.dangerRed,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: noteController,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Optional Note',
                      hintText: 'e.g. Monthly finance charge',
                      filled: true,
                      fillColor: secondarySurface,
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
                        borderSide: BorderSide(color: borderColor, width: 1.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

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
                          onPressed: () async {
                            final amount = double.tryParse(
                                  amountController.text.trim(),
                                ) ??
                                0.0;
                            if (amount <= 0) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text('Enter a valid fee amount.'),
                                ),
                              );
                              return;
                            }
                            HapticFeedback.heavyImpact();
                            final expenseCats = ref
                                .read(categoriesProvider)
                                .where((c) => c.categoryType == 'EXPENSE')
                                .toList();
                            final feeCat = expenseCats.isNotEmpty
                                ? expenseCats.firstWhere(
                                    (c) =>
                                        c.name.toLowerCase().contains('bill') ||
                                        c.name.toLowerCase().contains('fee') ||
                                        c.name.toLowerCase().contains('bank') ||
                                        c.name.toLowerCase().contains('other'),
                                    orElse: () => expenseCats.first,
                                  )
                                : null;

                            final noteText = noteController.text.trim();
                            final description = noteText.isNotEmpty
                                ? '$selectedFeeType — $noteText'
                                : selectedFeeType;

                            await ref
                                .read(transactionsProvider.notifier)
                                .addTransaction(
                                  flowDirection: 'OUTFLOW',
                                  transactionType: 'EXPENSE',
                                  amount: amount,
                                  categoryId: feeCat?.id,
                                  accountId: creditCard.id,
                                  baseCurrencyAmount: amount,
                                  exchangeRate: 1.0,
                                  timestamp: DateTime.now(),
                                  description: description,
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '$selectedFeeType added to ${creditCard.name}.',
                                  ),
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.dangerRed,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Record Charge',
                            style: TextStyle(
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
      ),
    );
  }

  // ===========================================================================
  // DAY OF MONTH PICKER (STATEMENT / DUE DAY FOR CREDIT CARDS)
  // ===========================================================================

  Future<int?> _pickDayOfMonth({
    required String title,
    required int? currentDay,
  }) async {
    HapticFeedback.selectionClick();
    return showAppModalSheet<int?>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
        final textPrimary =
            isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
        final textMuted =
            isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
        final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);

        return AppModalSheet(
          maxHeightFactor: 0.56,
          includeKeyboardInset: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  if (currentDay != null)
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, -1), // -1 = clear
                      child: Text(
                        'Clear',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: textMuted,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: 31,
                  itemBuilder: (_, i) {
                    final day = i + 1;
                    final isSel = currentDay == day;
                    return InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(ctx, day);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSel ? emerald : secondarySurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: isSel ? Colors.white : textPrimary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // INTERACTIVE ACCOUNT / CREDIT CARD DETAIL HUB SHEET
  // ===========================================================================

  void _showAccountDetailSheet({
    required Account account,
    required List<Transaction> allTransactions,
    required List<AppCategory> categories,
    required bool isDark,
  }) {
    HapticFeedback.selectionClick();
    final isCredit = account.isCreditCard;
    final emerald = isDark ? _kEmeraldDark : _kEmeraldLight;
    final textPrimary =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);
    final secondarySurface = AppModalSheet.secondarySurfaceColor(isDark);
    final borderColor = AppModalSheet.borderColor(isDark);

    final now = DateTime.now();
    final accountTxs = allTransactions
        .where(
          (tx) =>
              tx.accountId == account.id ||
              tx.transferTargetAccountId == account.id,
        )
        .toList();

    double monthInflow = 0.0;
    double monthOutflow = 0.0;
    for (final tx in accountTxs) {
      if (tx.timestamp.year == now.year && tx.timestamp.month == now.month) {
        if (tx.flowDirection == 'INFLOW') {
          monthInflow += tx.amount;
        } else if (tx.flowDirection == 'OUTFLOW') {
          monthOutflow += tx.amount;
        } else if (tx.flowDirection == 'TRANSFER') {
          if (tx.transferTargetAccountId == account.id) {
            monthInflow += tx.amount;
          } else if (tx.accountId == account.id) {
            monthOutflow += tx.amount;
          }
        }
      }
    }

    final recentAccountTxs = accountTxs.take(5).toList();
    final dueLabel = _dueCountdownLabel(account);
    final utilPct = (account.creditUtilization * 100).round();
    final utilColor = _utilizationColor(account.creditUtilization, emerald);

    showAppModalSheet<void>(
      context: context,
      builder: (ctx) => AppModalSheet(
        maxHeightFactor: 0.86,
        includeKeyboardInset: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Account Header
              Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: secondarySurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Icon(
                          _iconForType(account.type),
                          size: 21,
                          color: textPrimary,
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: account.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppModalSheet.surfaceColor(isDark),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),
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
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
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
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: emerald.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(5),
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
                          '${_labelForType(account.type)} • ${accountTxs.length} ${accountTxs.length == 1 ? 'transaction' : 'transactions'}',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Balance / Credit Limit Summary Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: secondarySurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isCredit ? 'Outstanding Balance' : 'Available Balance',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: textMuted,
                          ),
                        ),
                        if (isCredit && account.creditLimit > 0)
                          Text(
                            '$utilPct% used',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: utilColor,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    CurrencyDisplay(
                      amount: isCredit ? -account.creditUsed : account.balance,
                      fitScale: true,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: isCredit && account.creditUsed > 0
                            ? AppTheme.dangerRed
                            : textPrimary,
                      ),
                    ),

                    if (isCredit && account.creditLimit > 0) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: account.creditUtilization,
                          minHeight: 6,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFFE2E8F0),
                          valueColor: AlwaysStoppedAnimation<Color>(utilColor),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),
                    Container(height: 1, color: borderColor),
                    const SizedBox(height: 12),

                    if (isCredit) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Available Credit',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                if (account.creditLimit > 0)
                                  CurrencyDisplay(
                                    amount: account.availableCredit,
                                    fitScale: true,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: emerald,
                                    ),
                                  )
                                else
                                  Text(
                                    'Set limit in Edit',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 26, color: borderColor),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Credit Limit',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                if (account.creditLimit > 0)
                                  CurrencyDisplay(
                                    amount: account.creditLimit,
                                    fitScale: true,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  )
                                else
                                  Text(
                                    'Not set',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (account.statementDay != null ||
                          account.dueDay != null) ...[
                        const SizedBox(height: 10),
                        Container(height: 1, color: borderColor),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              account.statementDay != null
                                  ? 'Statement: Day ${account.statementDay}'
                                  : 'Billing Cycle',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: textMuted,
                              ),
                            ),
                            if (dueLabel != null)
                              Text(
                                dueLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: emerald,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${DateFormat('MMM').format(now)} In',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                CurrencyDisplay(
                                  amount: monthInflow,
                                  fitScale: true,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 26, color: borderColor),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${DateFormat('MMM').format(now)} Out',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                CurrencyDisplay(
                                  amount: monthOutflow,
                                  fitScale: true,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: monthOutflow > 0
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
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 1-Tap Quick Actions Row
              Row(
                children: [
                  if (isCredit) ...[
                    Expanded(
                      child: _buildSheetQuickAction(
                        icon: Icons.payments_rounded,
                        label: 'Pay Bill',
                        secondarySurface: emerald.withValues(alpha: 0.14),
                        borderColor: emerald.withValues(alpha: 0.45),
                        textPrimary: emerald,
                        onTap: () {
                          Navigator.pop(ctx);
                          _showPayCardBillSheet(account);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSheetQuickAction(
                        icon: Icons.percent_rounded,
                        label: 'Add Fee',
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        onTap: () {
                          Navigator.pop(ctx);
                          _showAddCardFeeSheet(account);
                        },
                      ),
                    ),
                  ] else ...[
                    Expanded(
                      child: _buildSheetQuickAction(
                        icon: Icons.swap_horiz_rounded,
                        label: 'Transfer',
                        secondarySurface: secondarySurface,
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        onTap: () {
                          Navigator.pop(ctx);
                          _showTransferModal();
                        },
                      ),
                    ),
                    if (!account.isDefault) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildSheetQuickAction(
                          icon: Icons.star_outline_rounded,
                          label: 'Default',
                          secondarySurface: secondarySurface,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(accountsProvider.notifier)
                                .setDefaultAccount(account.id);
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content:
                                    Text('"${account.name}" set as default.'),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildSheetQuickAction(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      secondarySurface: secondarySurface,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      onTap: () {
                        Navigator.pop(ctx);
                        _showAccountFormSheet(existing: account);
                      },
                    ),
                  ),
                  if (!account.isSystem) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSheetQuickAction(
                        icon: Icons.delete_outline_rounded,
                        label: 'Remove',
                        secondarySurface:
                            AppTheme.dangerRed.withValues(alpha: 0.10),
                        borderColor: AppTheme.dangerRed.withValues(alpha: 0.35),
                        textPrimary: AppTheme.dangerRed,
                        onTap: () {
                          Navigator.pop(ctx);
                          _confirmDeleteAccount(context, account);
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // Recent Activity for this Account
              Text(
                'RECENT ACTIVITY',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 8),
              if (recentAccountTxs.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: secondarySurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'No transactions recorded for this account yet.',
                    style: TextStyle(fontSize: 12.5, color: textMuted),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: secondarySurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    children: List.generate(recentAccountTxs.length, (i) {
                      final tx = recentAccountTxs[i];
                      final isLast = i == recentAccountTxs.length - 1;
                      final isInflow = tx.flowDirection == 'INFLOW';
                      final isTransfer = tx.flowDirection == 'TRANSFER';
                      final cat = categories.firstWhere(
                        (c) => c.id == tx.categoryId,
                        orElse: () => AppCategory(
                          id: '',
                          name: isTransfer ? 'Transfer' : 'General',
                          icon: isTransfer
                              ? Icons.swap_horiz_rounded
                              : Icons.payments_rounded,
                          spent: 0,
                          budget: 0,
                          color: emerald,
                          categoryType: 'EXPENSE',
                        ),
                      );

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                Icon(cat.icon, size: 17, color: textMuted),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tx.description ?? cat.name,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        DateFormat('dd MMM, HH:mm')
                                            .format(tx.timestamp),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                CurrencyDisplay(
                                  amount: isInflow
                                      ? tx.amount
                                      : (isTransfer ? tx.amount : -tx.amount),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: isInflow
                                        ? emerald
                                        : (isTransfer
                                            ? textPrimary
                                            : AppTheme.dangerRed),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isLast)
                            Padding(
                              padding: const EdgeInsets.only(left: 42, right: 14),
                              child: Container(height: 1, color: borderColor),
                            ),
                        ],
                      );
                    }),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetQuickAction({
    required IconData icon,
    required String label,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: secondarySurface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: textPrimary),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // UNIFIED ADD / EDIT ACCOUNT FORM SHEET (WITH CREDIT CARD CONFIG)
  // ===========================================================================

  void _showAccountFormSheet({Account? existing}) {
    HapticFeedback.lightImpact();
    final isEditing = existing != null;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final balanceController = TextEditingController(
      text: existing == null
          ? ''
          : (existing.balance == 0.0
              ? '0'
              : (existing.balance.abs() == existing.balance.abs().roundToDouble()
                  ? existing.balance.abs().toInt().toString()
                  : existing.balance.abs().toString())),
    );
    final creditLimitController = TextEditingController(
      text: existing != null && existing.creditLimit > 0
          ? (existing.creditLimit == existing.creditLimit.roundToDouble()
              ? existing.creditLimit.toInt().toString()
              : existing.creditLimit.toString())
          : '',
    );

    String selectedType =
        existing != null && existing.type != 'loan' ? existing.type : 'checking';
    Color selectedColor = existing?.color ?? _swatchColors.first;
    bool isDefault = existing?.isDefault ?? ref.read(accountsProvider).isEmpty;
    int? statementDay = existing?.statementDay;
    int? dueDay = existing?.dueDay;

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
            final isCredit = selectedType == 'credit';

            return AppModalSheet(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                    const SizedBox(height: 18),

                    // Account Type Pills (at top so form adapts immediately)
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
                    const SizedBox(height: 14),

                    // Account Name
                    TextField(
                      controller: nameController,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: isCredit ? 'Card Name' : 'Account Name',
                        hintText: isCredit
                            ? 'e.g. Visa Platinum, Amex'
                            : 'e.g. Main Bank, Cash Wallet',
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

                    // Credit Card Specific Fields: Credit Limit + Statement & Due Day
                    if (isCredit) ...[
                      TextField(
                        controller: creditLimitController,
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
                          labelText: 'Credit Limit',
                          hintText: 'e.g. 200000',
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
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildDaySelectorBox(
                              label: 'STATEMENT DAY',
                              value: statementDay != null
                                  ? 'Day $statementDay'
                                  : 'Optional',
                              isSelected: statementDay != null,
                              secondarySurface: secondarySurface,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                              onTap: () async {
                                final picked = await _pickDayOfMonth(
                                  title: 'Statement Day',
                                  currentDay: statementDay,
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    statementDay = picked == -1 ? null : picked;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildDaySelectorBox(
                              label: 'PAYMENT DUE DAY',
                              value: dueDay != null ? 'Day $dueDay' : 'Optional',
                              isSelected: dueDay != null,
                              secondarySurface: secondarySurface,
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                              onTap: () async {
                                final picked = await _pickDayOfMonth(
                                  title: 'Payment Due Day',
                                  currentDay: dueDay,
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    dueDay = picked == -1 ? null : picked;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Balance Field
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
                          labelText: isCredit
                              ? 'Current Outstanding Balance (Optional)'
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
                                    isCredit
                                        ? 'Outstanding Balance'
                                        : 'Current Balance',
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
                              amount: isCredit
                                  ? -existing.creditUsed
                                  : existing.balance,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: isCredit && existing.creditUsed > 0
                                    ? AppTheme.dangerRed
                                    : textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Color Tag Picker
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
                                    ? (isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A))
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
                                    content:
                                        Text('Please enter an account name.'),
                                  ),
                                );
                                return;
                              }
                              HapticFeedback.mediumImpact();
                              final parsedLimit = double.tryParse(
                                    creditLimitController.text.trim(),
                                  ) ??
                                  0.0;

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
                                      creditLimit: isCredit ? parsedLimit : 0.0,
                                      statementDay:
                                          isCredit ? statementDay : null,
                                      clearStatementDay:
                                          !isCredit || statementDay == null,
                                      dueDay: isCredit ? dueDay : null,
                                      clearDueDay: !isCredit || dueDay == null,
                                    );
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Account updated.'),
                                  ),
                                );
                              } else {
                                final rawBalance = double.tryParse(
                                      balanceController.text.trim(),
                                    ) ??
                                    0.0;
                                // Store credit card outstanding debt as negative
                                final initialBalance = isCredit
                                    ? -rawBalance.abs()
                                    : rawBalance;
                                ref.read(accountsProvider.notifier).addAccount(
                                      name,
                                      initialBalance,
                                      selectedType,
                                      selectedColor,
                                      isDefault: isDefault,
                                      creditLimit: isCredit ? parsedLimit : 0.0,
                                      statementDay:
                                          isCredit ? statementDay : null,
                                      dueDay: isCredit ? dueDay : null,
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

  Widget _buildDaySelectorBox({
    required String label,
    required String value,
    required bool isSelected,
    required Color secondarySurface,
    required Color borderColor,
    required Color textPrimary,
    required Color textMuted,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: secondarySurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? textPrimary : textMuted,
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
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
    final transactions = ref.watch(transactionsProvider);
    final categories = ref.watch(categoriesProvider);
    final isPrivacyEnabled = ref.watch(privacyModeProvider);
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

    // Per-account transaction counts & liquid reference total
    final Map<String, int> txCountByAccount = {};
    for (final tx in transactions) {
      txCountByAccount[tx.accountId] =
          (txCountByAccount[tx.accountId] ?? 0) + 1;
      if (tx.transferTargetAccountId != null) {
        txCountByAccount[tx.transferTargetAccountId!] =
            (txCountByAccount[tx.transferTargetAccountId!] ?? 0) + 1;
      }
    }

    double positiveLiquidTotal = 0.0;
    for (final acc in accounts) {
      if (!acc.isCreditCard && acc.balance > 0) {
        positiveLiquidTotal += acc.balance;
      }
    }

    final filteredAccounts = accounts.where((acc) {
      switch (_selectedFilter) {
        case 'BANK':
          return acc.type == 'checking' || acc.type == 'savings';
        case 'CASH':
          return acc.type == 'cash';
        case 'CREDIT':
          return acc.isCreditCard;
        case 'ALL':
        default:
          return true;
      }
    }).toList();

    final liquidFiltered =
        filteredAccounts.where((a) => !a.isCreditCard).toList();
    final creditFiltered =
        filteredAccounts.where((a) => a.isCreditCard).toList();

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
              icon: isPrivacyEnabled
                  ? AppIcons.privacyHidden
                  : AppIcons.privacyVisible,
              tooltip: isPrivacyEnabled ? 'Show Balances' : 'Hide Balances',
              cardColor: cardColor,
              borderColor: borderColor,
              iconColor: textPrimary,
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(privacyModeProvider.notifier).togglePrivacyMode();
              },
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
                // Thumb-Friendly Primary Actions (Add Account & Transfer)
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _showAccountFormSheet(),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_rounded, size: 18, color: emerald),
                              const SizedBox(width: 7),
                              Text(
                                'Add Account',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _showTransferModal,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.swap_horiz_rounded,
                                size: 18,
                                color: textPrimary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                'Transfer',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Filter Pills
                if (accounts.length >= 2) ...[
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildFilterPill(
                          label: 'All',
                          value: 'ALL',
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          textMuted: textMuted,
                        ),
                        _buildFilterPill(
                          label: 'Bank',
                          value: 'BANK',
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          textMuted: textMuted,
                        ),
                        _buildFilterPill(
                          label: 'Cash',
                          value: 'CASH',
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          textMuted: textMuted,
                        ),
                        _buildFilterPill(
                          label: 'Credit Cards',
                          value: 'CREDIT',
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          textMuted: textMuted,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                if (filteredAccounts.isEmpty)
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
                          accounts.isEmpty
                              ? 'No Accounts Yet'
                              : 'No Matching Accounts',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          accounts.isEmpty
                              ? 'Tap "Add Account" above to link your first bank account, wallet, or credit card.'
                              : 'Try switching to another filter above.',
                          style: TextStyle(fontSize: 12.5, color: textMuted),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (liquidFiltered.isNotEmpty) ...[
                    _buildSectionHeader(
                      title: 'CASH & BANK',
                      count: liquidFiltered.length,
                      unit: 'account',
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildAccountsGroupCard(
                      items: liquidFiltered,
                      referenceTotal: positiveLiquidTotal,
                      txCountByAccount: txCountByAccount,
                      allTransactions: transactions,
                      categories: categories,
                      isDark: isDark,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textMuted: textMuted,
                      emerald: emerald,
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (creditFiltered.isNotEmpty) ...[
                    _buildSectionHeader(
                      title: 'CREDIT CARDS',
                      count: creditFiltered.length,
                      unit: 'card',
                      textMuted: textMuted,
                    ),
                    const SizedBox(height: 8),
                    _buildAccountsGroupCard(
                      items: creditFiltered,
                      referenceTotal: 0.0,
                      txCountByAccount: txCountByAccount,
                      allTransactions: transactions,
                      categories: categories,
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
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildFilterPill({
    required String label,
    required String value,
    required bool isDark,
    required Color cardColor,
    required Color borderColor,
    required Color textMuted,
  }) {
    final isSelected = _selectedFilter == value;
    final activeBg = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final activeFg = isDark ? const Color(0xFF0B0D10) : Colors.white;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _selectedFilter = value);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? activeBg : borderColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? activeFg : textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required String unit,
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
            '$count ${count == 1 ? unit : '${unit}s'}',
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
    required double referenceTotal,
    required Map<String, int> txCountByAccount,
    required List<Transaction> allTransactions,
    required List<AppCategory> categories,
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
            final isCredit = account.isCreditCard;
            final txCount = txCountByAccount[account.id] ?? 0;

            final double barRatio;
            final Color barColor;
            final String subtitleText;

            if (isCredit) {
              barRatio = account.creditUtilization;
              barColor = _utilizationColor(barRatio, emerald);
              final dueLabel = _dueCountdownLabel(account);
              final utilPct = (barRatio * 100).round();
              if (dueLabel != null && account.creditLimit > 0) {
                subtitleText = '$dueLabel • $utilPct% used';
              } else if (dueLabel != null) {
                subtitleText = dueLabel;
              } else if (account.creditLimit > 0) {
                subtitleText = 'Credit Card • $utilPct% used';
              } else {
                subtitleText =
                    'Credit Card • $txCount ${txCount == 1 ? 'txn' : 'txns'}';
              }
            } else {
              barRatio = referenceTotal > 0 && account.balance > 0
                  ? (account.balance / referenceTotal).clamp(0.0, 1.0)
                  : 0.0;
              barColor = account.color;
              final sharePct = (barRatio * 100).round();
              subtitleText =
                  '${_labelForType(account.type)} • $txCount ${txCount == 1 ? 'txn' : 'txns'}${sharePct > 0 ? ' • $sharePct%' : ''}';
            }

            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showAccountDetailSheet(
                      account: account,
                      allTransactions: allTransactions,
                      categories: categories,
                      isDark: isDark,
                    ),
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

                          // Name, Meta & Utilization / Allocation Bar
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
                                  subtitleText,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (isCredit
                                    ? account.creditLimit > 0
                                    : barRatio > 0) ...[
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: barRatio,
                                      minHeight: 3,
                                      backgroundColor: isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : const Color(0xFFE2E8F0),
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(barColor),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Balance + Sub-label
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              CurrencyDisplay(
                                amount: isCredit
                                    ? -account.creditUsed
                                    : account.balance,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: isCredit && account.creditUsed > 0
                                      ? AppTheme.dangerRed
                                      : textPrimary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              if (isCredit && account.creditLimit > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Avail ',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: textMuted,
                                      ),
                                    ),
                                    CurrencyDisplay(
                                      amount: account.availableCredit,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: emerald,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  isCredit ? 'Outstanding' : 'Available',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: textMuted,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: textMuted.withValues(alpha: 0.6),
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
