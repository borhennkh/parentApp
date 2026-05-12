// Top-of-dashboard widgets:
//   BondScore meter, family streak pills, vault progress card, quick actions.
//
// Renders entirely off the v2 gamification API. Quick-action row links into
// the kudos / co-adventure / surprise screens.

import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';
import 'co_adventure_create_screen.dart';
import 'family_vault_setup_screen.dart';
import 'influence_dashboard_screen.dart';
import 'kudos_send_screen.dart';
import 'love_locker_screen.dart';
import 'surprise_cubby_screen.dart';

class BondDashboardScreen extends StatefulWidget {
  const BondDashboardScreen({
    super.key,
    required this.pairingId,
    required this.parentId,
    required this.childId,
  });
  final String pairingId;
  final String parentId;
  final String childId;

  @override
  State<BondDashboardScreen> createState() => _BondDashboardScreenState();
}

class _BondDashboardScreenState extends State<BondDashboardScreen> {
  final _api = BondingApi();
  FamilyVault? _vault;
  List<FamilyStreak> _streaks = const [];
  InfluenceBalance _influence = InfluenceBalance.empty;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait<dynamic>([
      _api.vaultFor(widget.pairingId),
      _api.streaks(widget.pairingId),
      _api.influence(widget.parentId),
    ]);
    if (!mounted) return;
    setState(() {
      _vault = results[0] as FamilyVault?;
      _streaks = results[1] as List<FamilyStreak>;
      _influence = results[2] as InfluenceBalance;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Family Bond')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(children: const [Padding(padding: EdgeInsets.all(80), child: Center(child: CircularProgressIndicator()))])
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _bondScoreCard(),
                  const SizedBox(height: 16),
                  _vaultCard(),
                  const SizedBox(height: 16),
                  _streakRow(),
                  const SizedBox(height: 20),
                  _quickActions(),
                ],
              ),
      ),
    );
  }

  Widget _bondScoreCard() {
    final score = _bondScore();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('BondScore', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(children: [
              Text('$score', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              const Text('/ 100', style: TextStyle(color: Colors.black54)),
              const Spacer(),
              ElevatedButton.icon(
                icon: const Icon(Icons.bolt, size: 18),
                label: Text('${_influence.availablePoints} Influence'),
                onPressed: () => _push(InfluenceDashboardScreen(parentId: widget.parentId)),
              ),
            ]),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: (score / 100).clamp(0, 1),
              minHeight: 10,
              backgroundColor: Colors.red.shade50,
              valueColor: const AlwaysStoppedAnimation(Colors.redAccent),
            ),
          ],
        ),
      ),
    );
  }

  int _bondScore() {
    // Lightweight derived score: combines vault progress + streak counts.
    final v = _vault?.progressPct ?? 0;
    final s = _streaks.fold<int>(0, (a, x) => a + x.currentCount.clamp(0, 30));
    return (v * 0.6 + s * 2).clamp(0, 100).toInt();
  }

  Widget _vaultCard() {
    final v = _vault;
    if (v == null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.lock, color: Colors.deepPurple),
          title: const Text('Set up a Family Vault'),
          subtitle: const Text('Pick a real-world reward to work toward together.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(FamilyVaultSetupScreen(pairingId: widget.pairingId)).then((_) => _load()),
        ),
      );
    }
    return Card(
      child: ListTile(
        leading: SizedBox(
          width: 50, height: 50,
          child: Stack(alignment: Alignment.center, children: [
            CircularProgressIndicator(
              value: (v.progressPct / 100).clamp(0, 1),
              strokeWidth: 6, color: Colors.indigo,
              backgroundColor: Colors.indigo.shade50,
            ),
            Text('${v.progressPct}%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ]),
        ),
        title: Text(v.realWorldReward.isEmpty ? 'Family Vault' : v.realWorldReward),
        subtitle: Text('${v.currentBondTokens} / ${v.targetBondTokens} BondTokens • ${v.status}'),
        trailing: v.status == 'COMPLETE'
            ? ElevatedButton(
                onPressed: () async {
                  await _api.confirmVault(v.id);
                  _load();
                },
                child: const Text('Confirm reward'),
              )
            : null,
      ),
    );
  }

  Widget _streakRow() {
    if (_streaks.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8, runSpacing: 4,
      children: _streaks.map((s) {
        IconData icon;
        switch (s.streakType) {
          case 'SYNC_DAY': icon = Icons.sync; break;
          case 'KINDNESS_ACT': icon = Icons.favorite_border; break;
          case 'CO_ADVENTURE_WIN': icon = Icons.celebration; break;
          default: icon = Icons.star;
        }
        return Chip(
          avatar: Icon(icon, size: 18),
          label: Text('${_label(s.streakType)}  ×${s.currentCount}'),
        );
      }).toList(),
    );
  }

  String _label(String t) {
    switch (t) {
      case 'SYNC_DAY': return 'Sync';
      case 'KINDNESS_ACT': return 'Kindness';
      case 'CO_ADVENTURE_WIN': return 'Quest';
      default: return t;
    }
  }

  Widget _quickActions() {
    return Row(
      children: [
        Expanded(child: _action(Icons.send, 'Kudos', () => _push(KudosSendScreen(
          pairingId: widget.pairingId, parentId: widget.parentId, childId: widget.childId,
        )))),
        const SizedBox(width: 8),
        Expanded(child: _action(Icons.explore, 'Adventure', () => _push(CoAdventureCreateScreen(
          pairingId: widget.pairingId,
        )))),
        const SizedBox(width: 8),
        Expanded(child: _action(Icons.card_giftcard, 'Cubby', () => _push(SurpriseCubbyScreen(
          pairingId: widget.pairingId, parentId: widget.parentId, childId: widget.childId,
        )))),
        const SizedBox(width: 8),
        Expanded(child: _action(Icons.history, 'Locker', () => _push(LoveLockerScreen(
          pairingId: widget.pairingId,
        )))),
      ],
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.deepPurple.shade50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Icon(icon, color: Colors.deepPurple),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  Future<T?> _push<T>(Widget w) {
    return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => w));
  }
}
