// Self-loading "this week" card for the parent's bond dashboard.
//
// Reads /v2/gamification/summary/week/<pairing_id> on mount. Modern layout
// matching BondPal palette: subtitle row of glanceable chips, headline
// stats, plus a "best streak" row when applicable.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import '../widgets/bond_design.dart';

class WeeklySummaryCard extends StatefulWidget {
  const WeeklySummaryCard({super.key, required this.pairingId});
  final String pairingId;
  @override
  State<WeeklySummaryCard> createState() => _WeeklySummaryCardState();
}

class _WeeklySummaryCardState extends State<WeeklySummaryCard> {
  final _api = BondingApi();
  WeeklySummary _data = WeeklySummary.empty();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await _api.weeklySummary(widget.pairingId);
    if (!mounted) return;
    setState(() {
      _data = s;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BondCard(
      child: _loading ? _loadingSkeleton() : _content(),
    );
  }

  Widget _loadingSkeleton() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BondSkeleton(width: 100, height: 16),
        SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          BondSkeleton(width: 64, height: 28, radius: 14),
          BondSkeleton(width: 64, height: 28, radius: 14),
          BondSkeleton(width: 64, height: 28, radius: 14),
          BondSkeleton(width: 64, height: 28, radius: 14),
        ]),
      ],
    );
  }

  Widget _content() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36, height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BondPal.purple.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.bar_chart_rounded,
                  size: 20, color: BondPal.purple),
            ),
            const SizedBox(width: 10),
            const Text('This week',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: BondPal.dark)),
            const Spacer(),
            if (_data.weekStart != null)
              Text('since ${_data.weekStart}',
                  style: const TextStyle(
                      fontSize: 11, color: BondPal.muted)),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chip('⭐', '${_data.starsEarned}', 'earned', BondPal.starGold),
            _chip('💎', '${_data.gemsEarned}', 'earned', BondPal.gemBlue),
            _chip('❤️', '${_data.bondTokensEarned}', 'bond', BondPal.pink),
            _chip('🎯', '${_data.activitiesTotal}', 'activities', BondPal.teal),
            _chip('💬', '${_data.kudosSent}', 'kudos', BondPal.purple),
            _chip('🗺️', '${_data.coAdventuresVerified}', 'quests', BondPal.amber),
            if (_data.achievementsUnlocked > 0)
              _chip('🏅', '${_data.achievementsUnlocked}', 'badges', BondPal.purpleDk),
            if (_data.questsCompleted > 0)
              _chip('✅', '${_data.questsCompleted}', 'done', BondPal.success),
          ],
        ),
        if (_data.bestStreakType != null && _data.bestStreakCount > 0) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: BondPal.amber.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: BondPal.amber.withOpacity(0.30)),
            ),
            child: Row(
              children: [
                const Text('🔥', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Best streak: ${_data.bestStreakCount}d ${_humanStreak(_data.bestStreakType!)}',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: BondPal.dark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _chip(String emoji, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 5),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: color)),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  color: BondPal.muted,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  String _humanStreak(String t) {
    switch (t) {
      case 'SYNC_DAY':         return 'sync';
      case 'KINDNESS_ACT':     return 'kindness';
      case 'CO_ADVENTURE_WIN': return 'quest';
      default:                 return t.toLowerCase().replaceAll('_', ' ');
    }
  }
}
