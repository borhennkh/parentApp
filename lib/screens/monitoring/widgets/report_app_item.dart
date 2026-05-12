import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import 'common.dart';

/// Read-only app row used in Device Usage screen. Never exposes a control.
class ReportAppItem extends StatelessWidget {
  final String appName;
  final String? iconBase64;
  final int timeMs;

  /// Progress value 0..1 (time / max in list).
  final double progress;

  /// Optional delay for staggered bar animations when rendered in a list.
  final int animationDelayMs;

  /// Number of discrete foreground sessions today. 0 hides the session line.
  final int sessionCount;

  /// Duration of the longest single session today (ms). 0 omits that half.
  final int longestSessionMs;

  const ReportAppItem({
    super.key,
    required this.appName,
    required this.iconBase64,
    required this.timeMs,
    required this.progress,
    this.animationDelayMs = 0,
    this.sessionCount = 0,
    this.longestSessionMs = 0,
  });

  String? _sessionLine() {
    if (sessionCount <= 0) return null;
    final left = sessionCount == 1 ? '1 session' : '$sessionCount sessions';
    if (longestSessionMs <= 60_000) return left;   // hide "longest < 1m"
    return '$left · longest ${fmtMs(longestSessionMs)}';
  }

  @override
  Widget build(BuildContext context) {
    final sessionLine = _sessionLine();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          AppIconView(iconBase64: iconBase64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        appName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      fmtMs(timeMs),
                      style: numStyle(
                        size: 13,
                        weight: FontWeight.w700,
                        color: AppColors.deepPurple,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
                if (sessionLine != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    sessionLine,
                    style: numStyle(
                      size: 11.5,
                      weight: FontWeight.w500,
                      color: AppColors.secondaryText,
                      height: 1.25,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  duration: Duration(milliseconds: 450 + animationDelayMs),
                  curve: Curves.easeOut,
                  tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                  builder: (_, v, __) => ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 4,
                      backgroundColor: AppColors.border,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.softTeal,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
