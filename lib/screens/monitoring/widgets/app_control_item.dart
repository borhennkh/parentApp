import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

/// Interactive app row used in App Usage screen.
///
/// Tapping anywhere on the row (including the trailing state pill) asks the
/// parent screen to open the State Picker for this app — the row itself
/// stays orchestration-free so it doesn't have to know about reason sheets,
/// limit sheets, or backend calls.
///
/// - Muted icon/text when blocked OR limited (both visually de-emphasised)
/// - Left accent stripe matches the app state color
/// - Status chip is the dominant action affordance (chevron makes it obvious)
class AppControlItem extends StatelessWidget {
  final AppUsageEntry app;
  final double progress;
  final bool toggling;
  final bool disabled;
  final Future<void> Function(AppUsageEntry) onTapState;
  final Future<void> Function(AppUsageEntry)? onQuickBlock;
  final Future<void> Function(AppUsageEntry)? onQuickUnblock;

  const AppControlItem({
    super.key,
    required this.app,
    required this.progress,
    required this.toggling,
    required this.onTapState,
    this.disabled = false,
    this.onQuickBlock,
    this.onQuickUnblock,
  });

  @override
  Widget build(BuildContext context) {
    final state = appStateOf(app);
    final style = styleOf(state);
    final muted = state != AppState.allowed;
    final hasAccent = muted;
    final nameColor = muted ? AppColors.secondaryText : AppColors.primaryText;
    final timeColor = muted ? AppColors.secondaryText : AppColors.deepPurple;

    void handleTap() {
      HapticFeedback.lightImpact();
      onTapState(app);
    }

    final core = InkWell(
      onTap: (disabled || toggling) ? null : handleTap,
      splashColor: AppColors.deepPurple.withOpacity(0.05),
      highlightColor: AppColors.deepPurple.withOpacity(0.03),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 10,
            bottom: 10,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 3,
              decoration: BoxDecoration(
                color: hasAccent
                    ? style.color.withOpacity(0.9)
                    : Colors.transparent,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(3),
                  bottomRight: Radius.circular(3),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                AppIconView(iconBase64: app.icon, muted: muted),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.appName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: nameColor,
                          letterSpacing: -0.1,
                        ),
                      ),
                      if (state == AppState.blocked &&
                          app.blockReason.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        BlockReasonCaption(reason: app.blockReason),
                      ] else if (state == AppState.limited) ...[
                        const SizedBox(height: 4),
                        LimitCaption(
                          dailyMinutes: app.limitMinutes,
                          allowedStartHour: app.allowedStartHour,
                          allowedEndHour: app.allowedEndHour,
                          todayUsageMs: app.timeMs,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _ProgressBar(
                              progress: progress,
                              muted: muted,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            app.timeMs > 0 ? fmtMs(app.timeMs) : '—',
                            style: numStyle(
                              size: 12,
                              weight: FontWeight.w700,
                              color: timeColor,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StateActionPill(
                  state: state,
                  loading: toggling,
                  disabled: disabled,
                  onTap: handleTap,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final canBlock   = !disabled && !toggling && state != AppState.blocked;
    final canUnblock = !disabled && !toggling && state == AppState.blocked;
    final useSwipe   = (onQuickBlock != null && canBlock) || (onQuickUnblock != null && canUnblock);
    if (!useSwipe) return core;

    return Dismissible(
      key: ValueKey('sw_${app.packageName}_${app.state}'),
      direction: canBlock ? DismissDirection.endToStart : DismissDirection.startToEnd,
      dismissThresholds: const {
        DismissDirection.endToStart:  0.35,
        DismissDirection.startToEnd:  0.35,
      },
      movementDuration: const Duration(milliseconds: 180),
      background: Container(
        color: const Color(0xFF38A169),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 22),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_open_rounded, color: Colors.white, size: 20),
            SizedBox(height: 3),
            Text('Unblock',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      secondaryBackground: Container(
        color: const Color(0xFFE53E3E),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.block_rounded, color: Colors.white, size: 20),
            SizedBox(height: 3),
            Text('Block',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        HapticFeedback.mediumImpact();
        if (direction == DismissDirection.endToStart) {
          onQuickBlock?.call(app); // fire-and-forget; spinner on pill shows progress
        } else {
          onQuickUnblock?.call(app);
        }
        return false; // always snap back; state is updated in place
      },
      child: core,
    );
  }
}

/// Trailing tap target on each row. Visually it's the StatusChip plus a
/// chevron — communicates "tap me to change the rule" without re-introducing
/// a binary toggle that can't represent the LIMITED state.
class StateActionPill extends StatelessWidget {
  final AppState state;
  final bool loading;
  final bool disabled;
  final VoidCallback onTap;

  const StateActionPill({
    super.key,
    required this.state,
    required this.loading,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = styleOf(state);
    if (loading) {
      return const SizedBox(
        width: 60,
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.deepPurple,
            ),
          ),
        ),
      );
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          decoration: BoxDecoration(
            color: style.color.withOpacity(0.11),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(style.icon, size: 13, color: style.color),
              const SizedBox(width: 5),
              Text(
                style.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: style.color,
                  letterSpacing: 0.2,
                ),
              ),
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 16, color: style.color),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double progress;
  final bool muted;

  const _ProgressBar({required this.progress, required this.muted});

  @override
  Widget build(BuildContext context) {
    final value = progress.clamp(0.0, 1.0);
    final fillColor = muted
        ? AppColors.secondaryText.withOpacity(0.35)
        : AppColors.softTeal;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 5,
            color: AppColors.border.withOpacity(0.6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: v.clamp(0.0, 1.0),
                child: Container(color: fillColor),
              ),
            ),
          ),
        );
      },
    );
  }
}
