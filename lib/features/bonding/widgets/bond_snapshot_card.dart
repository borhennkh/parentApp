// Compact "Family Bond" snapshot for the parent's Home tab.
//
// Self-loads level + best streak from /v2/gamification/level and /streak
// for the active child. Display-only — full interactions live on the Bond
// tab (BondDashboardScreen).

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

const _kPurple = Color(0xFF7A5AF8);
const _kDarkTitle = Color(0xFF2D1B69);
const _kMuted = Color(0xFF9893B4);

class BondSnapshotCard extends StatefulWidget {
  const BondSnapshotCard({super.key, required this.pairingId});
  final String pairingId;

  @override
  State<BondSnapshotCard> createState() => _BondSnapshotCardState();
}

class _BondSnapshotCardState extends State<BondSnapshotCard> {
  final _api = BondingApi();
  ChildLevelInfo _level = ChildLevelInfo.empty();
  int _bestStreak = 0;
  String _bestStreakType = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant BondSnapshotCard old) {
    super.didUpdateWidget(old);
    if (old.pairingId != widget.pairingId) _load();
  }

  Future<void> _load() async {
    if (widget.pairingId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final lvl = await _api.childLevel(widget.pairingId);
    // Best-streak comes from the weekly summary aggregation.
    final ws = await _api.weeklySummary(widget.pairingId);
    if (!mounted) return;
    setState(() {
      _level = lvl;
      _bestStreak = ws.bestStreakCount;
      _bestStreakType = ws.bestStreakType ?? '';
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_kPurple.withAlpha(18), const Color(0xFFFFF1F4)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kPurple.withAlpha(40)),
      ),
      child: _loading
          ? const SizedBox(
              height: 64,
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(_level.emoji, style: const TextStyle(fontSize: 26)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.favorite_rounded, size: 14, color: _kPurple),
                        SizedBox(width: 4),
                        Text('Family Bond',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _kPurple,
                                letterSpacing: 0.3)),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        'Level ${_level.level} — ${_level.title}',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _kDarkTitle),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _bestStreak > 0
                            ? '🔥  $_bestStreak-day ${_bestStreakType.toLowerCase().replaceAll('_', ' ')} streak'
                            : 'No active streak yet',
                        style: const TextStyle(
                            fontSize: 12, color: _kMuted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: _kMuted),
              ],
            ),
    );
  }
}
