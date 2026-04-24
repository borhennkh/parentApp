import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

class CategoryBreakdownCard extends StatelessWidget {
  final List<CategoryBreakdown> breakdown;

  const CategoryBreakdownCard({super.key, required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final ordered = [
      for (final cat in CategoryMeta.order)
        ...breakdown.where((b) => b.category == cat),
    ];

    return SectionCard(
      title: 'By category',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StackedBar(items: ordered),
          const SizedBox(height: 14),
          ...ordered.asMap().entries.map((entry) {
            final i = entry.key;
            final b = entry.value;
            final meta = CategoryMeta.of(b.category);
            final isLast = i == ordered.length - 1;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: meta.color.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(meta.icon, size: 15, color: meta.color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          b.category,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.primaryText,
                          ),
                        ),
                      ),
                      Text(
                        fmtMs(b.timeMs),
                        style: numStyle(
                          size: 13,
                          weight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${b.percent.toStringAsFixed(0)}%',
                          textAlign: TextAlign.right,
                          style: numStyle(
                            size: 12,
                            weight: FontWeight.w500,
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Divider(height: 1, color: AppColors.border.withOpacity(0.6)),
              ],
            );
          }),
        ],
      ),
    );
  }
}

/// Segmented stacked bar. Each category becomes its own rounded tile with a
/// tiny gap between it and the next — a modern look that reads faster than a
/// flat continuous bar and makes tiny slices still visually legible.
class _StackedBar extends StatelessWidget {
  final List<CategoryBreakdown> items;

  const _StackedBar({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Container(
        height: 10,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(5),
        ),
      );
    }
    return SizedBox(
      height: 12,
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Expanded(
              flex: (items[i].percent * 10).round().clamp(1, 1000),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 420 + i * 70),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Opacity(
                  opacity: v,
                  child: Container(
                    decoration: BoxDecoration(
                      color: CategoryMeta.of(items[i].category).color,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
            if (i < items.length - 1) const SizedBox(width: 2),
          ],
        ],
      ),
    );
  }
}
