import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

/// Insights list with severity ranking.
///
/// The first (highest-severity) insight renders as a prominent **hero row**
/// (large tinted icon tile, bold headline, colored left-accent). Remaining
/// insights render as compact rows — same style as before, just smaller.
///
/// Backend sorts by severity and caps the list, so this widget doesn't need
/// to re-rank.
class InsightsCard extends StatelessWidget {
  final List<InsightItem> insights;

  const InsightsCard({super.key, required this.insights});

  IconData _icon(String key) {
    switch (key) {
      case 'shield_ok':   return Icons.shield_outlined;
      case 'shield_warn': return Icons.warning_amber_rounded;
      case 'top_app':     return Icons.star_outline_rounded;
      case 'trend_down':  return Icons.trending_down_rounded;
      case 'trend_up':    return Icons.trending_up_rounded;
      case 'clock':       return Icons.access_time_rounded;
      default:            return Icons.info_outline_rounded;
    }
  }

  Color _color(String key) {
    switch (key) {
      case 'shield_ok':   return const Color(0xFF43A047);
      case 'shield_warn': return const Color(0xFFFB8C00);
      case 'top_app':     return AppColors.softTeal;
      case 'trend_down':  return const Color(0xFF43A047);
      case 'trend_up':    return AppColors.softRed;
      case 'clock':       return AppColors.deepPurple;
      default:            return AppColors.deepPurple;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (insights.isEmpty) return const SizedBox.shrink();

    final hero = insights.first;
    final rest = insights.skip(1).toList();

    return SectionCard(
      title: 'Insights',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeroInsightRow(
            item: hero,
            color: _color(hero.icon),
            iconData: _icon(hero.icon),
          ),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 6),
            Divider(height: 1, color: AppColors.border.withOpacity(0.6)),
            ...rest.asMap().entries.map((entry) {
              final i = entry.key;
              final item = entry.value;
              final isLast = i == rest.length - 1;
              return Column(
                children: [
                  _CompactInsightRow(
                    item: item,
                    color: _color(item.icon),
                    iconData: _icon(item.icon),
                  ),
                  if (!isLast)
                    Divider(height: 1, color: AppColors.border.withOpacity(0.6)),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }
}

/// Prominent top-of-card insight. Larger icon tile, heavier text, and a
/// colored 3px left accent so the row reads as the "headline" of the card.
class _HeroInsightRow extends StatelessWidget {
  final InsightItem item;
  final Color color;
  final IconData iconData;

  const _HeroInsightRow({
    required this.item,
    required this.color,
    required this.iconData,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(0.10),
            color.withOpacity(0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: color.withOpacity(0.9), width: 3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.18),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(iconData, size: 22, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              item.text,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactInsightRow extends StatelessWidget {
  final InsightItem item;
  final Color color;
  final IconData iconData;

  const _CompactInsightRow({
    required this.item,
    required this.color,
    required this.iconData,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(iconData, size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item.text,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.primaryText,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
