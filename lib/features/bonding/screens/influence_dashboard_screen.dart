import 'package:flutter/material.dart';

import '../data/bonding_api.dart';
import '../models/bonding_models.dart';

class InfluenceDashboardScreen extends StatefulWidget {
  const InfluenceDashboardScreen({super.key, required this.parentId});
  final String parentId;

  @override
  State<InfluenceDashboardScreen> createState() => _InfluenceDashboardScreenState();
}

class _InfluenceDashboardScreenState extends State<InfluenceDashboardScreen> {
  final _api = BondingApi();
  InfluenceBalance _bal = InfluenceBalance.empty;
  List<Superpower> _powers = const [];
  bool _loading = true;
  String? _flash;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait<dynamic>([
      _api.influence(widget.parentId),
      _api.superpowers(widget.parentId),
    ]);
    if (!mounted) return;
    setState(() {
      _bal = results[0] as InfluenceBalance;
      _powers = results[1] as List<Superpower>;
      _loading = false;
    });
  }

  Future<void> _spend(String powerType) async {
    final ok = await _api.spendSuperpower(parentId: widget.parentId, powerType: powerType);
    setState(() => _flash = ok ? '$powerType activated' : 'Could not activate (cap or budget)');
    _load();
  }

  String _labelFor(String pk) {
    switch (pk) {
      case 'STREAK_BOOST': return 'Streak Boost  (2× rewards 24h)';
      case 'GIFT_TIME': return 'Gift Time  (+20 min screen time)';
      case 'SURPRISE_CUBBY': return 'Surprise Cubby';
      case 'AVATAR_IN_STORY': return 'Avatar in Story';
      default: return pk;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Influence Dashboard')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: Colors.amber.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        const Icon(Icons.bolt, color: Colors.amber, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${_bal.availablePoints} points available',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                              Text('Week of ${_bal.weekOf} • spent ${_bal.spentPoints}',
                                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_flash != null) Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_flash!, style: TextStyle(color: _flash!.contains('not') ? Colors.red : Colors.green)),
                  ),
                  const Text('Parent Superpowers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 6),
                  ..._powers.map((p) => Card(
                        child: ListTile(
                          leading: Icon(p.used ? Icons.check_circle : Icons.bolt,
                              color: p.used ? Colors.green : (p.affordable ? Colors.amber : Colors.grey)),
                          title: Text(_labelFor(p.powerType)),
                          subtitle: Text('Cost ${p.cost} pts'),
                          trailing: FilledButton(
                            onPressed: (!p.used && p.affordable) ? () => _spend(p.powerType) : null,
                            child: Text(p.used ? 'Used' : 'Activate'),
                          ),
                        ),
                      )),
                ],
              ),
            ),
    );
  }
}
