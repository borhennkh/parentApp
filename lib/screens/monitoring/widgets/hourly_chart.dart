import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

class HourlyChart extends StatelessWidget {
  final List<HourlyBucket> buckets;
  final String? peakLabel;
  final int? firstUseTs;   // epoch ms — enables "First 7:12a" moment chip
  final int? lastUseTs;    // epoch ms — enables "Last 10:48p" moment chip

  const HourlyChart({
    super.key,
    required this.buckets,
    this.peakLabel,
    this.firstUseTs,
    this.lastUseTs,
  });

  /// Past-hour bars below this threshold stay on the default neutral color
  /// rather than inheriting a category tint — a 20-second incidental check of
  /// Instagram shouldn't make the whole 3pm bar scream "Social".
  static const int _categoryColorMinMs = 60_000; // 1 min

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: "Today's usage",
      trailing: (peakLabel != null && peakLabel!.isNotEmpty)
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time_rounded, size: 13, color: AppColors.secondaryText),
                const SizedBox(width: 4),
                Text(
                  'Peak $peakLabel',
                  style: numStyle(
                    size: 12,
                    weight: FontWeight.w500,
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
            )
          : null,
      child: buckets.isEmpty
          ? _empty()
          : _chart(),
    );
  }

  Widget _empty() {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: AppColors.lightPurpleTint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.hourglass_empty_rounded, size: 18, color: AppColors.secondaryText),
          SizedBox(width: 8),
          Text(
            'Hourly data will appear after the next sync',
            style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
          ),
        ],
      ),
    );
  }

  Widget _chart() {
    final maxMs = buckets.fold<int>(0, (acc, b) => math.max(acc, b.timeMs));
    final now = DateTime.now();

    // Which categories actually showed up today? Drives the legend so we
    // don't show 6 chips when only 2 were used.
    final categoriesPresent = <String>{};
    for (final b in buckets) {
      if (b.timeMs >= _categoryColorMinMs && b.topCategory != null) {
        categoriesPresent.add(b.topCategory!);
      }
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final barW = constraints.maxWidth / 24;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 72,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(24, (h) {
                  final bucket = buckets.firstWhere(
                    (b) => b.hour == h,
                    orElse: () => HourlyBucket(hour: h, timeMs: 0),
                  );
                  final frac = maxMs > 0 ? bucket.timeMs / maxMs : 0.0;
                  final isCurrent = h == now.hour;
                  final isFuture = h > now.hour;

                  final barColor = _colorFor(bucket, isCurrent: isCurrent, isFuture: isFuture);

                  return TweenAnimationBuilder<double>(
                    duration: Duration(milliseconds: 300 + h * 12),
                    curve: Curves.easeOut,
                    tween: Tween(begin: 0, end: isFuture ? 0.0 : frac),
                    builder: (_, v, __) => Container(
                      width: barW,
                      height: math.max(3, 68 * v),
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 6),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _HourLabel('12am'),
                _HourLabel('6am'),
                _HourLabel('12pm'),
                _HourLabel('6pm'),
                _HourLabel('11pm'),
              ],
            ),
            if (_MomentsStrip.hasAny(firstUseTs, peakLabel, lastUseTs)) ...[
              const SizedBox(height: 12),
              _MomentsStrip(
                firstUseTs: firstUseTs,
                peakLabel: peakLabel,
                lastUseTs: lastUseTs,
              ),
            ],
            if (categoriesPresent.isNotEmpty) ...[
              const SizedBox(height: 10),
              _CategoryLegend(present: categoriesPresent),
            ],
          ],
        );
      },
    );
  }

  Color _colorFor(
    HourlyBucket bucket, {
    required bool isCurrent,
    required bool isFuture,
  }) {
    if (isFuture) return AppColors.border;
    if (isCurrent) return AppColors.deepPurple;
    if (bucket.timeMs <= 0) return AppColors.border;
    // Below threshold OR no category yet (older device payload) → neutral.
    if (bucket.timeMs < _categoryColorMinMs || bucket.topCategory == null) {
      return AppColors.softTeal.withOpacity(0.75);
    }
    return CategoryMeta.of(bucket.topCategory!).color.withOpacity(0.85);
  }
}

class _HourLabel extends StatelessWidget {
  final String text;
  const _HourLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: numStyle(
        size: 10,
        weight: FontWeight.w500,
        color: AppColors.secondaryText,
        letterSpacing: 0.2,
      ),
    );
  }
}

/// One-line narrative of the day's bookends + peak: `First 7:12a · Peak 5p ·
/// Last 10:48p`. Turns the chart from a shape into a story. Any of the three
/// chips can be absent when we lack the data; the strip hides entirely when
/// nothing is available (e.g. older device build before moments was added).
class _MomentsStrip extends StatelessWidget {
  final int? firstUseTs;
  final String? peakLabel;
  final int? lastUseTs;

  const _MomentsStrip({
    required this.firstUseTs,
    required this.peakLabel,
    required this.lastUseTs,
  });

  static bool hasAny(int? firstTs, String? peak, int? lastTs) {
    return (firstTs != null && firstTs > 0) ||
        (peak != null && peak.isNotEmpty) ||
        (lastTs != null && lastTs > 0);
  }

  /// "7:12a" / "10:48p" — short lower-case suffix, minute precision.
  static String _fmtClock(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
    final h24 = dt.hour;
    final m = dt.minute.toString().padLeft(2, '0');
    final suffix = h24 >= 12 ? 'p' : 'a';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:$m$suffix';
  }

  @override
  Widget build(BuildContext context) {
    final parts = <_MomentChip>[];
    if (firstUseTs != null && firstUseTs! > 0) {
      parts.add(_MomentChip(label: 'First', value: _fmtClock(firstUseTs!)));
    }
    if (peakLabel != null && peakLabel!.isNotEmpty) {
      // peakLabel already comes formatted like "5pm – 6pm"; keep it concise.
      parts.add(_MomentChip(label: 'Peak', value: peakLabel!));
    }
    if (lastUseTs != null && lastUseTs! > 0) {
      parts.add(_MomentChip(label: 'Last', value: _fmtClock(lastUseTs!)));
    }

    if (parts.isEmpty) return const SizedBox.shrink();

    final children = <Widget>[];
    for (var i = 0; i < parts.length; i++) {
      children.add(parts[i]);
      if (i < parts.length - 1) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '·',
            style: TextStyle(fontSize: 12, color: AppColors.secondaryText),
          ),
        ));
      }
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }
}

class _MomentChip extends StatelessWidget {
  final String label;
  final String value;
  const _MomentChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
            ),
          ),
          TextSpan(
            text: value,
            style: numStyle(
              size: 12,
              weight: FontWeight.w700,
              color: AppColors.primaryText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact legend that lists only the categories that colored a bar today.
/// Kept as tiny dot + label pairs — the goal is to explain the colors, not
/// to become a second category breakdown.
class _CategoryLegend extends StatelessWidget {
  final Set<String> present;
  const _CategoryLegend({required this.present});

  @override
  Widget build(BuildContext context) {
    final ordered = [
      for (final cat in CategoryMeta.order)
        if (present.contains(cat)) cat,
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      children: [
        for (final cat in ordered)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: CategoryMeta.of(cat).color.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                cat,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
