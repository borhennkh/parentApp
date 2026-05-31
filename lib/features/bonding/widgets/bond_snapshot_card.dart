// Compact "Family Bond" snapshot for the parent's Home tab.
//
// Self-loads level + best streak from /v2/gamification/level + /summary/week.
// Display-only — full interactions live on the Bond tab.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import 'bond_design.dart';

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
          colors: [
            BondPal.purple.withOpacity(0.10),
            const Color(0xFFFFF1F4),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: BondPal.purple.withOpacity(0.25)),
      ),
      child: _loading
          ? const SizedBox(
              height: 60,
              child: Center(
                child: SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: BondPal.purple),
                ),
              ),
            )
          : Row(
              children: [
                Container(
                  width: 56, height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: BondPal.purple.withOpacity(0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(_level.emoji,
                      style: const TextStyle(fontSize: 30)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: BondPal.purple,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('Family Bond',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: 0.3)),
                        ),
                      ]),
                      const SizedBox(height: 6),
                      Text(
                        'Level ${_level.level} — ${_level.title}',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: BondPal.dark),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _bestStreak > 0
                            ? '🔥  $_bestStreak-day ${_bestStreakType.toLowerCase().replaceAll('_', ' ')} streak'
                            : _level.starsToNextLevel > 0
                                ? '${_level.starsToNextLevel}⭐ to next level'
                                : 'Top tier reached!',
                        style: const TextStyle(
                            fontSize: 12, color: BondPal.muted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: BondPal.muted),
              ],
            ),
    );
  }
}
