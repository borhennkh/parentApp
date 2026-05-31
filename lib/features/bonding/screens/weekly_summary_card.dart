// Self-loading "this week" card for the parent's bond dashboard.
//
// Reads /v2/gamification/summary/week/<pairing_id> on mount. Shows the
// family's weekly activity at a glance — currency flows, activities count,
// kudos, co-adventures, vault progress.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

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
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'This week',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                if (_data.weekStart != null)
                  Text(
                    'since ${_data.weekStart}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _chip('⭐', '${_data.starsEarned}', 'earned'),
                _chip('💎', '${_data.gemsEarned}', 'earned'),
                _chip('❤️', '${_data.bondTokensEarned}', 'bond'),
                _chip('🎯', '${_data.activitiesTotal}', 'activities'),
                _chip('💬', '${_data.kudosSent}', 'kudos'),
                _chip('🗺️', '${_data.coAdventuresVerified}', 'adventures'),
                if (_data.achievementsUnlocked > 0)
                  _chip('🏅', '${_data.achievementsUnlocked}', 'new badges'),
                if (_data.questsCompleted > 0)
                  _chip('✅', '${_data.questsCompleted}', 'quests'),
              ],
            ),
            if (_data.bestStreakType != null) ...[
              const Divider(height: 24),
              Row(
                children: [
                  const Text('🔥', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Best streak: ${_data.bestStreakCount} '
                      '${_data.bestStreakType?.toLowerCase().replaceAll('_', ' ')}',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String emoji, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.deepPurple.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 6),
          Text(value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}
