import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/preference_service.dart';
import '../services/number_format_service.dart';
import '../constants/currencies.dart';

class CurrencyDisplay extends ConsumerWidget {
  final double amount;
  final TextStyle? style;
  final bool showSign;
  final bool withSymbol;
  final bool fitScale;

  const CurrencyDisplay({
    super.key,
    required this.amount,
    this.style,
    this.showSign = true,
    this.withSymbol = true,
    this.fitScale = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPrivacyEnabled = ref.watch(privacyModeProvider);
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final separatorFormat = ref.watch(numberSeparatorFormatProvider);
    final decimalDigits = ref.watch(decimalDigitsProvider);
    final withSpace = ref.watch(currencySpacingProvider);
    final baseStyle = style ?? Theme.of(context).textTheme.bodyMedium;
    final textStyle = baseStyle?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final symbol = worldCurrencies[baseCurrency] ?? '\$';

    final String displayText;
    if (isPrivacyEnabled) {
      final space = withSpace ? ' ' : '';
      displayText = showSign && withSymbol ? '$symbol$space••••' : '••••';
    } else {
      displayText = NumberFormatService.formatAmount(
        amount: amount,
        separatorFormat: separatorFormat,
        decimalDigits: decimalDigits,
        withSpace: withSpace,
        currencySymbol: withSymbol ? symbol : null,
        showSign: showSign,
      );
    }

    final textWidget = Text(
      displayText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: isPrivacyEnabled ? textStyle?.copyWith(letterSpacing: 2) : textStyle,
    );

    if (fitScale) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: textWidget,
      );
    }

    return textWidget;
  }
}
