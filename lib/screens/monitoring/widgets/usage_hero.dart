import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

/// Today's screen time hero block. Read-only.
///
/// Headline = 52pt total. Below it a colored **delta pill** (vs yesterday,
/// min-based so "12 min less than yesterday" reads literally) + a quiet
/// **vs 7-day average** line. We deliberately dropped the fuzzy
/// "Low/Normal/Moderate/High" chip — it looked decisive but carried no
/// real threshold for the parent to act on.
class UsageHero extends StatelessWidget {
  final TodaySummaryPayload? summary;
  final bool syncing;

  const UsageHero({super.key, required this.summary, this.syncing = false});

  String _lastSyncLine() {
    final ts = summary?.lastUploadAt;
    if (ts == null || ts == 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Synced just now';
    if (diff.inMinutes < 60) return 'Synced ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Synced ${diff.inHours}h ago';
    return 'Synced ${diff.inDays}d ago';
  }

  /// Null when we can't meaningfully compare today to yesterday
  /// (one side is 0). Otherwise a compact `↑/↓ 25m vs yesterday` view.
  _DeltaView? _yesterdayDelta() {
    final s = summary;
    if (s == null) return null;
    if (s.todayScreenTime <= 0 || s.yesterdayScreenTime <= 0) return null;
    final diffMs = s.todayScreenTime - s.yesterdayScreenTime;
    final diffMin = diffMs ~/ 60000;
    if (diffMin.abs() < 5) {
      return const _DeltaView(
        sign: _DeltaSign.neutral,
        label: 'Same as yesterday',
      );
    }
    final sign = diffMin > 0 ? _DeltaSign.up : _DeltaSign.down;
    final arrow = diffMin > 0 ? '↑' : '↓';
    return _DeltaView(
      sign: sign,
      label: '$arrow ${_fmtShort(diffMin.abs())} vs yesterday',
    );
  }

  /// One-liner below the pill: how today compares to the 7-day average.
  /// Null when we have no average yet (new device / no prior days).
  String? _averageLine() {
    final s = summary;
    if (s == null || s.weeklyAverage <= 0 || s.todayScreenTime <= 0) {
      return null;
    }
    final diffMin = (s.todayScreenTime - s.weeklyAverage) ~/ 60000;
    if (diffMin.abs() < 3) return 'Right on your 7-day average';
    final amount = _fmtShort(diffMin.abs());
    if (diffMin > 0) return '$amount above your 7-day average';
    return '$amount below your 7-day average';
  }

  /// "25m" or "1h 20m" — stripped-down hours:minutes format for the pill and
  /// average line. We avoid the full `fmtMs` which always emits "Xh Ym" even
  /// for trivial amounts.
  static String _fmtShort(int totalMin) {
    if (totalMin <= 0) return '0m';
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h <= 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = fmtMs(summary?.todayScreenTime ?? 0);
    final delta = _yesterdayDelta();
    final avgLine = _averageLine();
    final sync = _lastSyncLine();

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF6A5EA0), // softer lift on top-left
            AppColors.deepPurple,
            AppColors.darkPurple,
          ],
          stops: [0.0, 0.55, 1.0],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: AppColors.purpleShadow,
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Quiet decorative glow — a 220px soft circle bleeding off the top-right
          // corner. Gives the flat card depth without looking like an actual
          // UI element.
          Positioned(
            right: -60,
            top: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withOpacity(0.08),
                    Colors.white.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "TODAY'S SCREEN TIME",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                    letterSpacing: 1.3,
                  ),
                ),
          const SizedBox(height: 8),
          Text(
            timeStr,
            style: numStyle(
              size: 54,
              weight: FontWeight.w800,
              color: Colors.white,
              height: 1.0,
              letterSpacing: -1.4,
            ),
          ),
          if (delta != null) ...[
            const SizedBox(height: 14),
            _DeltaPill(view: delta),
          ],
          if (avgLine != null) ...[
            SizedBox(height: delta != null ? 8 : 14),
            Row(
              children: [
                const Icon(
                  Icons.timeline_rounded,
                  size: 13,
                  color: Colors.white60,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    avgLine,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (syncing || sync.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (syncing) ...[
                  const SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Syncing with device…',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ] else
                  Text(
                    sync,
                    style: numStyle(
                      size: 12,
                      weight: FontWeight.w500,
                      color: Colors.white54,
                    ),
                  ),
              ],
            ),
          ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _DeltaSign { up, down, neutral }

class _DeltaView {
  final _DeltaSign sign;
  final String label;
  const _DeltaView({required this.sign, required this.label});
}

/// Colored pill placed directly under the hero number. Its role is the single
/// most important glance on the page: *is today trending worse or better?*
///
/// Colors chosen for readability on the deep-purple hero:
///  - up   → salmon ("more screen time" reads as concerning)
///  - down → mint   ("less screen time" reads as positive)
///  - flat → neutral white wash
class _DeltaPill extends StatelessWidget {
  final _DeltaView view;
  const _DeltaPill({required this.view});

  Color _bg() {
    switch (view.sign) {
      case _DeltaSign.up:
        return const Color(0xFFFFB4B4).withOpacity(0.22);
      case _DeltaSign.down:
        return const Color(0xFFA6E9B6).withOpacity(0.22);
      case _DeltaSign.neutral:
        return Colors.white.withOpacity(0.14);
    }
  }

  Color _fg() {
    switch (view.sign) {
      case _DeltaSign.up:
        return const Color(0xFFFFC1C1); // light salmon on purple
      case _DeltaSign.down:
        return const Color(0xFFB6F0C5); // light mint on purple
      case _DeltaSign.neutral:
        return Colors.white70;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _bg(),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        view.label,
        style: numStyle(
          size: 13,
          weight: FontWeight.w700,
          color: _fg(),
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
