import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';

String fmtMs(int ms) {
  if (ms <= 0) return '0m';
  final m = ms ~/ 60000;
  final h = m ~/ 60;
  final rm = m % 60;
  if (h > 0) return '${h}h ${rm}m';
  return '${rm}m';
}

/// Tabular (monospaced) digits so 11m / 22m / 33m never jitter when they sit
/// in a column or animate up and down. Use everywhere a number or duration
/// is rendered. Wraps `TextStyle` so callers still control size/weight/color.
const List<FontFeature> kNumFeatures = [FontFeature.tabularFigures()];

TextStyle numStyle({
  required double size,
  FontWeight weight = FontWeight.w600,
  Color color = AppColors.primaryText,
  double? height,
  double? letterSpacing,
}) {
  return TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    fontFeatures: kNumFeatures,
  );
}

/// Semantic app lifecycle state — derives from the backend `state` enum.
/// Keeps UI behavior uniform (colors, labels, icons) across cards.
enum AppState { allowed, blocked, limited }

AppState appStateOf(AppUsageEntry e) {
  switch (e.state.toUpperCase()) {
    case 'BLOCKED':
      return AppState.blocked;
    case 'LIMITED':
      return AppState.limited;
    default:
      return AppState.allowed;
  }
}

class StateStyle {
  final Color color;
  final String label;
  final IconData icon;
  const StateStyle(this.color, this.label, this.icon);
}

const Color kAllowedGreen = Color(0xFF3A9D57);
const Color kLimitedAmber = Color(0xFFE08A00);

StateStyle styleOf(AppState s) {
  switch (s) {
    case AppState.blocked:
      return const StateStyle(AppColors.softRed, 'Blocked', Icons.block_rounded);
    case AppState.limited:
      return const StateStyle(kLimitedAmber, 'Limited', Icons.timer_outlined);
    case AppState.allowed:
      return const StateStyle(kAllowedGreen, 'Allowed', Icons.check_circle_rounded);
  }
}

/// Small colored pill that shows the app lifecycle state (allowed / blocked /
/// limited). Keep it narrow so it never competes with the app name.
class StatusChip extends StatelessWidget {
  final AppState state;
  final bool dense;

  const StatusChip({
    super.key,
    required this.state,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = styleOf(state);
    final vpad = dense ? 2.0 : 3.0;
    final hpad = dense ? 6.0 : 8.0;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: hpad, vertical: vpad),
      decoration: BoxDecoration(
        color: s.color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: dense ? 10 : 11, color: s.color),
          const SizedBox(width: 4),
          Text(
            s.label,
            style: TextStyle(
              fontSize: dense ? 10 : 11,
              fontWeight: FontWeight.w700,
              color: s.color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiny `Blocked · <reason>` caption shown under the app name on blocked rows.
/// Empty reason should be handled by the caller (don't render the widget at
/// all in that case) — this widget assumes there is something worth showing.
class BlockReasonCaption extends StatelessWidget {
  final String reason;

  const BlockReasonCaption({super.key, required this.reason});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.info_outline_rounded,
            size: 11, color: AppColors.softRed.withOpacity(0.85)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            reason,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.softRed.withOpacity(0.95),
              letterSpacing: 0.05,
            ),
          ),
        ),
      ],
    );
  }
}

/// `32 / 45 min · 16:00–19:00` caption shown under the app name on LIMITED
/// rows, with an optional amber mini-bar showing today's progress toward the
/// daily budget. All three fields may be omitted — the widget renders only
/// the parts present.
class LimitCaption extends StatelessWidget {
  final int? dailyMinutes;
  final int? allowedStartHour;
  final int? allowedEndHour;
  // Today's foreground time in ms. When non-null AND a daily budget exists,
  // the caption switches from "45 min/day" → "used / budget min" and renders
  // a thin amber progress bar underneath. Lets the parent see the rule
  // *biting* without opening a separate reports screen.
  final int? todayUsageMs;

  const LimitCaption({
    super.key,
    this.dailyMinutes,
    this.allowedStartHour,
    this.allowedEndHour,
    this.todayUsageMs,
  });

  String _formatMinutes(int m) {
    if (m < 60) return '${m}m';
    final h = m ~/ 60;
    final rm = m % 60;
    return rm == 0 ? '${h}h' : '${h}h ${rm}m';
  }

  String _format() {
    final parts = <String>[];
    final cap = dailyMinutes;
    if (cap != null && cap > 0) {
      final ms = todayUsageMs;
      if (ms != null) {
        // round-up so 1-second of usage isn't shown as "0 / 45m"
        final usedMin = ((ms + 59_999) ~/ 60_000).clamp(0, cap * 2);
        parts.add('${_formatMinutes(usedMin)} / ${_formatMinutes(cap)} today');
      } else {
        parts.add('${_formatMinutes(cap)}/day');
      }
    }
    final s = allowedStartHour;
    final e = allowedEndHour;
    if (s != null && e != null) {
      String fmt(int hh) => '${hh.toString().padLeft(2, '0')}:00';
      parts.add('${fmt(s)}–${fmt(e)}');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final text = _format();
    if (text.isEmpty) return const SizedBox.shrink();

    final cap = dailyMinutes;
    final ms = todayUsageMs;
    final showBar = cap != null && cap > 0 && ms != null;
    final progress = !showBar
        ? 0.0
        : (ms / (cap * 60_000.0)).clamp(0.0, 1.0);
    final exceeded = showBar && progress >= 1.0;
    final barColor = exceeded ? AppColors.softRed : kLimitedAmber;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined,
                size: 11, color: barColor.withOpacity(0.9)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: barColor.withOpacity(0.95),
                  letterSpacing: 0.05,
                ),
              ),
            ),
          ],
        ),
        if (showBar) ...[
          const SizedBox(height: 4),
          SizedBox(
            width: 110,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Container(
                  height: 3,
                  color: AppColors.border.withOpacity(0.6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: v.clamp(0.0, 1.0),
                      child: Container(color: barColor),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Color + icon metadata for each semantic category. Kept in one place so
/// Reports and App Usage look consistent.
class CategoryMeta {
  final Color color;
  final IconData icon;
  const CategoryMeta(this.color, this.icon);

  static const _map = <String, CategoryMeta>{
    'Games':         CategoryMeta(Color(0xFF6C5CE7), Icons.sports_esports_outlined),
    'Social':        CategoryMeta(Color(0xFF2EC4B6), Icons.people_outline_rounded),
    'Communication': CategoryMeta(Color(0xFF5E548E), Icons.chat_bubble_outline_rounded),
    'Education':     CategoryMeta(Color(0xFF43A047), Icons.menu_book_rounded),
    'Entertainment': CategoryMeta(Color(0xFFFB8C00), Icons.play_circle_outline_rounded),
    'Other':         CategoryMeta(Color(0xFF6C757D), Icons.apps_rounded),
  };

  static CategoryMeta of(String category) =>
      _map[category] ?? _map['Other']!;

  /// Fixed display order used across Reports and App Usage.
  static const List<String> order = [
    'Games', 'Social', 'Communication', 'Education', 'Entertainment', 'Other',
  ];
}

/// 40x40 base64 app icon with a neutral fallback.
class AppIconView extends StatelessWidget {
  final String? iconBase64;
  final double size;
  final bool muted;

  const AppIconView({
    super.key,
    this.iconBase64,
    this.size = 40,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.lightPurpleTint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.android,
        size: size * 0.7,
        color: AppColors.secondaryText,
      ),
    );

    Widget img = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: iconBase64 != null
          ? Image.memory(
              base64Decode(iconBase64!),
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => fallback,
            )
          : fallback,
    );

    if (muted) {
      img = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0.33, 0.33, 0.33, 0, 0,
          0,    0,    0,    1, 0,
        ]),
        child: Opacity(opacity: 0.7, child: img),
      );
    }
    return img;
  }
}

/// Reusable card with a bolded title and an optional trailing widget.
class SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets padding;

  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border.withOpacity(0.45), width: 0.8),
        boxShadow: const [
          BoxShadow(color: AppColors.shadowLight, blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class NoDeviceView extends StatelessWidget {
  const NoDeviceView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.deepPurple.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.devices_outlined,
                size: 32,
                color: AppColors.deepPurple,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No device paired yet',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pair the child app and start the monitoring server to see data here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.secondaryText,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
