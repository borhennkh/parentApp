import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

class BlockedTimeline extends StatelessWidget {
  final List<RecentAttempt> attempts;
  final int totalAll;

  const BlockedTimeline({
    super.key,
    required this.attempts,
    required this.totalAll,
  });

  @override
  Widget build(BuildContext context) {
    if (attempts.isEmpty) {
      return SectionCard(
        title: 'Blocked attempts',
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF43A047).withOpacity(0.1),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.check_circle_outline_rounded,
                size: 18,
                color: Color(0xFF43A047),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Nothing blocked yet',
              style: TextStyle(fontSize: 14, color: AppColors.secondaryText),
            ),
          ],
        ),
      );
    }

    // Group by local calendar date so 2- or 3-day-old attempts don't blur
    // together under a single "Earlier" bucket. Keys are ISO dates
    // (yyyy-MM-dd); the display header comes from the server.
    final groups = <String, List<RecentAttempt>>{};
    final headers = <String, String>{};
    for (final a in attempts) {
      final key = a.attemptDate.isNotEmpty
          ? a.attemptDate
          : '_${a.dayHeader}';  // fallback for legacy payloads
      groups.putIfAbsent(key, () => []).add(a);
      headers.putIfAbsent(key, () => a.dayHeader);
    }
    // Newest date first; ISO yyyy-MM-dd sorts lexically so descending order works.
    final ordered = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    final truncated = totalAll > attempts.length;

    return SectionCard(
      title: 'Blocked attempts',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...ordered.expand((gKey) {
            final items = groups[gKey]!;
            final header = headers[gKey] ?? gKey;
            return [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  header,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              ...items.asMap().entries.map((e) {
                final i = e.key;
                final a = e.value;
                final time = a.timeHm;
                final isLast = i == items.length - 1;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              AppIconView(iconBase64: a.icon),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: AppColors.softRed,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.cardWhite,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.block_rounded,
                                    size: 9,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.appName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                                if (a.reason.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  _AttemptReasonChip(reason: a.reason),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            time,
                            style: numStyle(
                              size: 13,
                              weight: FontWeight.w500,
                              color: AppColors.secondaryText,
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
              const SizedBox(height: 12),
            ];
          }),
          if (truncated)
            Text(
              '+ ${totalAll - attempts.length} more not shown',
              style: numStyle(
                size: 12,
                weight: FontWeight.w500,
                color: AppColors.secondaryText,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
        ],
      ),
    );
  }
}

/// Small pill next to an attempt row explaining *why* the device blocked it.
/// The device emits three codes (Layer 2 enforcement); anything else is
/// labelled generically so unknown future reasons still render something.
class _AttemptReasonChip extends StatelessWidget {
  final String reason;

  const _AttemptReasonChip({required this.reason});

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (reason) {
      'PARENT_BLOCKED' => (
          'By parent',
          AppColors.softRed,
          Icons.block_rounded,
        ),
      'DAILY_BUDGET_REACHED' => (
          'Daily limit',
          const Color(0xFFE08A00),
          Icons.timer_off_outlined,
        ),
      'OUTSIDE_ALLOWED_HOURS' => (
          'Outside hours',
          const Color(0xFFE08A00),
          Icons.schedule_rounded,
        ),
      _ => (
          reason,
          AppColors.secondaryText,
          Icons.info_outline_rounded,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
