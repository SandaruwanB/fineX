import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'app_components.dart';

class FlowSegmentedControl extends StatelessWidget {
  final String selectedValue; // 'EXPENSE' | 'INCOME' | 'TRANSFER'
  final ValueChanged<String> onValueChanged;

  const FlowSegmentedControl({
    super.key,
    required this.selectedValue,
    required this.onValueChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emerald = isDark ? const Color(0xFF10B981) : const Color(0xFF059669);
    final textMuted =
        isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B);

    final Color activeColor = selectedValue == 'EXPENSE'
        ? AppTheme.dangerRed
        : emerald;

    const segments = [
      ('Expense', 'EXPENSE'),
      ('Income', 'INCOME'),
      ('Transfer', 'TRANSFER'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppModalSheet.secondarySurfaceColor(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppModalSheet.borderColor(isDark)),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        children: segments.map((seg) {
          final isSelected = selectedValue == seg.$2;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onValueChanged(seg.$2);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Text(
                  seg.$1,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: isSelected ? Colors.white : textMuted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
