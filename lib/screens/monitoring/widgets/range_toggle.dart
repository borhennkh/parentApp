import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

/// Today / 7 Days segmented control used on the Device Usage screen.
class RangeToggle extends StatelessWidget {
  final bool showWeekly;
  final ValueChanged<bool> onChanged;

  const RangeToggle({
    super.key,
    required this.showWeekly,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withOpacity(0.5), width: 0.8),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (_, c) {
          final halfW = c.maxWidth / 2;
          return Stack(
            children: [
              // Sliding thumb — the selected pill smoothly animates between
              // the two slots, giving the whole control an iOS-style feel.
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: showWeekly ? halfW : 0,
                top: 0,
                bottom: 0,
                width: halfW,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.deepPurple,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.deepPurple.withOpacity(0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  _Option(label: 'Today',  selected: !showWeekly, onTap: () => onChanged(false)),
                  _Option(label: '7 Days', selected: showWeekly,  onTap: () => onChanged(true)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
                color: selected ? Colors.white : AppColors.secondaryText,
              ),
              child: Text(label, textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}
